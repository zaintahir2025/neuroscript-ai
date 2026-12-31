// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/ai_orchestration.dart
//
// Central failure classification, connectivity checks and circuit breaker for
// the online AI provider. The breaker stops repeated calls during a known
// quota limit or outage, retries only after a cooldown, and never retries
// permanently invalid credentials or model settings.
// ============================================================================

import 'dart:async';
import 'dart:io';
import 'dart:math';

enum AiFailureKind {
  offline,
  network,
  timeout,
  rateLimited,
  auth,
  modelNotFound,
  invalidRequest,
  contentBlocked,
  server,
  malformed,
  misconfigured,
  unknown,
}

/// A classified online-AI failure. Messages are safe to show in diagnostics:
/// they never contain API keys, prompts or student content.
class AiProviderException implements Exception {
  const AiProviderException(
    this.kind,
    this.message, {
    this.retryAfterSeconds,
    this.statusCode,
    this.permanent = false,
  });

  final AiFailureKind kind;
  final String message;
  final int? retryAfterSeconds;
  final int? statusCode;
  final bool permanent;

  bool get transient => switch (kind) {
    AiFailureKind.offline ||
    AiFailureKind.network ||
    AiFailureKind.timeout ||
    AiFailureKind.rateLimited ||
    AiFailureKind.server ||
    AiFailureKind.malformed => true,
    _ => false,
  };

  @override
  String toString() => 'AiProviderException(${kind.name})';
}

/// Distinguishes a missing connection from a reachable network that cannot
/// reach the AI provider. DNS is only a fast pre-check; the HTTP call itself
/// remains the proof that the provider is reachable.
abstract interface class ConnectivityProbe {
  Future<bool> canReach(String host);
}

class DnsConnectivityProbe implements ConnectivityProbe {
  const DnsConnectivityProbe({this.timeout = const Duration(seconds: 3)});

  final Duration timeout;

  @override
  Future<bool> canReach(String host) async {
    try {
      final addresses = await InternetAddress.lookup(host).timeout(timeout);
      return addresses.isNotEmpty;
    } on Object {
      return false;
    }
  }
}

enum CircuitState { closed, open, halfOpen, misconfigured }

/// Circuit breaker for one online provider. Normal calls are allowed in
/// [CircuitState.closed]. After a failure the circuit opens until a cooldown
/// ends. The next call is a single half-open probe; success closes the circuit
/// and failure backs off further. Invalid credentials/model settings open the
/// circuit permanently until settings change (a new service instance/reset).
class ProviderGate {
  ProviderGate({
    required this.providerLabel,
    this.baseCooldown = const Duration(seconds: 15),
    this.maxCooldown = const Duration(minutes: 5),
    double Function()? jitter,
  }) : _jitter = jitter ?? Random().nextDouble;

  final String providerLabel;
  final Duration baseCooldown;
  final Duration maxCooldown;
  final double Function() _jitter;

  DateTime? _openUntil;
  bool _misconfigured = false;
  bool _probeInFlight = false;
  int _consecutiveFailures = 0;
  int _cooldownStep = 0;
  AiFailureKind? _lastFailure;
  String? _lastError;
  DateTime? _lastSuccessAt;

  int get consecutiveFailures => _consecutiveFailures;
  AiFailureKind? get lastFailure => _lastFailure;
  String? get lastError => _lastError;
  DateTime? get lastSuccessAt => _lastSuccessAt;
  DateTime? get openUntil => _openUntil;

  CircuitState stateAt(DateTime now) {
    if (_misconfigured) return CircuitState.misconfigured;
    final until = _openUntil;
    if (until == null) return CircuitState.closed;
    return now.isBefore(until) ? CircuitState.open : CircuitState.halfOpen;
  }

  /// Returns true when a call may be attempted. A half-open circuit allows
  /// only one probe call at a time.
  bool tryAcquire(DateTime now) {
    if (_misconfigured) return false;
    final until = _openUntil;
    if (until == null) return true;
    if (now.isBefore(until)) return false;
    if (_probeInFlight) return false;
    _probeInFlight = true;
    return true;
  }

  void recordSuccess(DateTime now) {
    _misconfigured = false;
    _openUntil = null;
    _probeInFlight = false;
    _consecutiveFailures = 0;
    _cooldownStep = 0;
    _lastFailure = null;
    _lastError = null;
    _lastSuccessAt = now;
  }

  void recordFailure(AiProviderException error, DateTime now) {
    // A safety block is a request outcome, not a provider outage. It must not
    // open the breaker or be retried through another provider.
    if (error.kind == AiFailureKind.contentBlocked) {
      _probeInFlight = false;
      return;
    }
    _consecutiveFailures++;
    _lastFailure = error.kind;
    _lastError = error.message;
    _probeInFlight = false;

    if (error.permanent) {
      _misconfigured = true;
      _openUntil = null;
      return;
    }

    final Duration base;
    if (error.kind == AiFailureKind.rateLimited) {
      final seconds = (error.retryAfterSeconds ?? 60).clamp(5, 900);
      base = Duration(seconds: seconds);
    } else {
      final factor = 1 << _cooldownStep.clamp(0, 4);
      final raw = switch (error.kind) {
        AiFailureKind.offline ||
        AiFailureKind.network => const Duration(seconds: 10),
        AiFailureKind.timeout => const Duration(seconds: 15),
        AiFailureKind.server ||
        AiFailureKind.malformed => const Duration(seconds: 20),
        _ => const Duration(seconds: 30),
      };
      base = Duration(milliseconds: raw.inMilliseconds * factor);
      _cooldownStep = (_cooldownStep + 1).clamp(0, 4);
    }

    final extraMs = (base.inMilliseconds * 0.25 * _jitter().clamp(0.0, 1.0))
        .round();
    var wait = Duration(milliseconds: base.inMilliseconds + extraMs);
    if (wait > maxCooldown) wait = maxCooldown;
    _openUntil = now.add(wait);
  }

  /// Clears a cooldown or misconfiguration after settings change or an
  /// explicit manual reset.
  void reset() {
    _misconfigured = false;
    _openUntil = null;
    _probeInFlight = false;
    _consecutiveFailures = 0;
    _cooldownStep = 0;
    _lastFailure = null;
    _lastError = null;
  }
}

/// Snapshot for the Settings diagnostics card.
class AiDiagnostics {
  const AiDiagnostics({
    required this.providerLabel,
    required this.cloudConfigured,
    required this.cloudAllowed,
    required this.cloudConsent,
    required this.offlineOnly,
    required this.circuitState,
    required this.consecutiveFailures,
    this.lastFailure,
    this.lastError,
    this.retryAt,
    this.lastSuccessAt,
    this.lastSource,
    this.cloudModel,
  });

  final String providerLabel;
  final bool cloudConfigured;
  final bool cloudAllowed;
  final bool cloudConsent;
  final bool offlineOnly;
  final CircuitState circuitState;
  final int consecutiveFailures;
  final AiFailureKind? lastFailure;
  final String? lastError;
  final DateTime? retryAt;
  final DateTime? lastSuccessAt;
  final String? lastSource;
  final String? cloudModel;
}
