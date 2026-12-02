// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: lib/core/app_config.dart
//
// Description:
//   Compile-time configuration for the M1–M3 mobile client and proxy demo.
//
// Key Concepts:
//   - Compile-Time Environment Injection (`--dart-define`): Reads `API_KEY`,
//     `PROXY_URL`, `DEMO_MODE`, and `ENABLE_CAPTURE` at build time so no
//     secrets are ever committed to source control.
//   - Environment-Aware Defaults: Automatically enables `demoMode` in debug
//     builds (`kDebugMode`) and falls back to standalone M3 synthesis when no
//     remote `API_KEY` is provided.
// ============================================================================

import 'package:flutter/foundation.dart';

/// Application configuration driven by `--dart-define`.
class AppConfig {
  const AppConfig({
    this.enableCapture = true,
    this.demoMode = false,
    this.proxyBaseUrl = 'https://localhost:5001',
    this.apiKey = '',
  });

  /// Whether the M3 camera capture flow is active.
  final bool enableCapture;

  /// When `true`, displays demo tags (e.g., 'Demo generator' badge), limitations
  /// disclaimers, and developer testing shortcuts. Set to `false` in production.
  final bool demoMode;

  /// Base URL for the ASP.NET Core proxy gateway.
  final String proxyBaseUrl;

  /// API key for authenticated proxy endpoints (never committed; injected via build environment).
  final String apiKey;

  /// Factory pulling configuration from compile-time environment definitions.
  ///
  /// Example: `flutter run --dart-define=DEMO_MODE=true`.
  factory AppConfig.fromEnvironment() {
    const capture = bool.fromEnvironment('ENABLE_CAPTURE', defaultValue: true);
    const hasDemoFlag = bool.hasEnvironment('DEMO_MODE');
    final demo = hasDemoFlag
        ? const bool.fromEnvironment('DEMO_MODE')
        : kDebugMode;

    const proxyUrl = String.fromEnvironment(
      'PROXY_URL',
      defaultValue: 'https://localhost:5001',
    );
    const key = String.fromEnvironment('API_KEY', defaultValue: '');

    return AppConfig(
      enableCapture: capture,
      demoMode: demo,
      proxyBaseUrl: proxyUrl,
      apiKey: key,
    );
  }

  /// Returns a copy of this [AppConfig] with the given fields replaced with new values.
  AppConfig copyWith({
    bool? enableCapture,
    bool? demoMode,
    String? proxyBaseUrl,
    String? apiKey,
  }) {
    return AppConfig(
      enableCapture: enableCapture ?? this.enableCapture,
      demoMode: demoMode ?? this.demoMode,
      proxyBaseUrl: proxyBaseUrl ?? this.proxyBaseUrl,
      apiKey: apiKey ?? this.apiKey,
    );
  }
}
