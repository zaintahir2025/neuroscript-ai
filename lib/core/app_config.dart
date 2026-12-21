// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: lib/core/app_config.dart
//
// Description:
//   Compile-time configuration for the M1–M3 mobile client.
//
// Key Concepts:
//   - Compile-Time Environment Injection (`--dart-define`): Reads `API_KEY`,
//     `PROXY_URL`, and `ENABLE_CAPTURE` at build time so secrets are not
//     committed to source control.
// ============================================================================

/// App display version. Keep in sync with `pubspec.yaml`.
const String kAppVersion = '0.4.2';

/// Application configuration driven by `--dart-define`.
class AppConfig {
  const AppConfig({
    this.enableCapture = true,
    this.proxyBaseUrl = 'https://localhost:5001',
    this.apiKey = '',
  });

  /// Whether the M3 camera capture flow is active.
  final bool enableCapture;

  /// Base URL for the ASP.NET Core proxy gateway.
  final String proxyBaseUrl;

  /// API key for authenticated proxy endpoints (never committed; injected via build environment).
  final String apiKey;

  bool get demoEnabled {
    final uri = Uri.tryParse(proxyBaseUrl);
    return apiKey.trim().isNotEmpty &&
        uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty;
  }

  /// Factory pulling configuration from compile-time environment definitions.
  ///
  /// Runtime settings are supplied through Flutter's `--dart-define` options.
  factory AppConfig.fromEnvironment() {
    const capture = bool.fromEnvironment('ENABLE_CAPTURE', defaultValue: true);
    const proxyUrl = String.fromEnvironment(
      'PROXY_URL',
      defaultValue: 'https://localhost:5001',
    );
    const key = String.fromEnvironment('API_KEY', defaultValue: '');

    return const AppConfig(
      enableCapture: capture,
      proxyBaseUrl: proxyUrl,
      apiKey: key,
    );
  }

  /// Returns a copy of this [AppConfig] with the given fields replaced with new values.
  AppConfig copyWith({
    bool? enableCapture,
    String? proxyBaseUrl,
    String? apiKey,
  }) {
    return AppConfig(
      enableCapture: enableCapture ?? this.enableCapture,
      proxyBaseUrl: proxyBaseUrl ?? this.proxyBaseUrl,
      apiKey: apiKey ?? this.apiKey,
    );
  }
}
