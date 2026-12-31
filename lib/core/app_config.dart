// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/core/app_config.dart
//
// Compile-time configuration for the optional .NET proxy and the Gemini model
// name. API keys are never compiled into the app: the proxy key comes from
// --dart-define for private builds, and a personal Gemini key is entered by
// the user and kept in FlutterSecureStorage.
// ============================================================================

/// App display version. Keep in sync with pubspec.yaml.
const String kAppVersion = '0.7.0';

/// Current Gemini Flash-Lite model on the free tier. Google recommends this
/// model in place of the deprecated gemini-2.5-flash and gemini-3.1-flash-lite.
const String kDefaultGeminiModel = 'gemini-3.5-flash-lite';

final RegExp _geminiModelPattern = RegExp(r'^gemini-[a-zA-Z0-9.-]+$');

class AppConfig {
  const AppConfig({
    this.proxyBaseUrl = 'https://localhost:5001',
    this.apiKey = '',
    this.geminiModel = kDefaultGeminiModel,
  });

  final String proxyBaseUrl;

  /// Shared client key for the private .NET proxy. Empty in the public APK.
  final String apiKey;

  final String geminiModel;

  /// True when the configured model name is safe to place in the Gemini URL.
  bool get geminiModelValid => _geminiModelPattern.hasMatch(geminiModel.trim());

  /// True when the build calls the .NET proxy with an API key.
  bool get proxyEnabled {
    final uri = Uri.tryParse(proxyBaseUrl);
    return apiKey.trim().isNotEmpty &&
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  factory AppConfig.fromEnvironment() {
    const proxyUrl = String.fromEnvironment(
      'PROXY_URL',
      defaultValue: 'https://localhost:5001',
    );
    const key = String.fromEnvironment('API_KEY', defaultValue: '');
    const geminiModel = String.fromEnvironment(
      'GEMINI_MODEL',
      defaultValue: kDefaultGeminiModel,
    );
    return const AppConfig(
      proxyBaseUrl: proxyUrl,
      apiKey: key,
      geminiModel: geminiModel,
    );
  }
}
