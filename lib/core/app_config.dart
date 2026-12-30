// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/core/app_config.dart
//
// Compile-time configuration. Keys come from --dart-define and are never stored
// in source control.
// ============================================================================

/// App display version. Keep in sync with pubspec.yaml.
const String kAppVersion = '0.6.0';

class AppConfig {
  const AppConfig({
    this.proxyBaseUrl = 'https://localhost:5001',
    this.apiKey = '',
    this.geminiApiKey = '',
    this.geminiModel = 'gemini-3.1-flash-lite',
  });

  final String proxyBaseUrl;
  final String apiKey;
  final String geminiApiKey;
  final String geminiModel;

  /// True when the build calls Gemini directly from the phone.
  bool get directGemini =>
      geminiApiKey.trim().isNotEmpty &&
      RegExp(r'^gemini-[a-zA-Z0-9.-]+$').hasMatch(geminiModel);

  /// True when the build calls the .NET proxy with an API key.
  bool get proxyEnabled {
    final uri = Uri.tryParse(proxyBaseUrl);
    return apiKey.trim().isNotEmpty &&
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  /// True when an online AI path is configured. Otherwise the app uses the
  /// on-device rule-based breakdown.
  bool get onlineEnabled => directGemini || proxyEnabled;

  factory AppConfig.fromEnvironment() {
    const proxyUrl = String.fromEnvironment(
      'PROXY_URL',
      defaultValue: 'https://localhost:5001',
    );
    const key = String.fromEnvironment('API_KEY', defaultValue: '');
    const geminiKey = String.fromEnvironment(
      'GEMINI_API_KEY',
      defaultValue: '',
    );
    const geminiModel = String.fromEnvironment(
      'GEMINI_MODEL',
      defaultValue: 'gemini-3.1-flash-lite',
    );
    return const AppConfig(
      proxyBaseUrl: proxyUrl,
      apiKey: key,
      geminiApiKey: geminiKey,
      geminiModel: geminiModel,
    );
  }
}
