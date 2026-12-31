// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/core/app_config.dart
//
// Compile-time configuration for the approved Supabase backend:
//   - Supabase project URL and publishable key (public values only)
//   - Supabase Edge Function URL for managed cloud AI (ai-chat)
//   - Optional direct Gemini model name for eligible developer testing.
// A personal Gemini key is entered by the user and kept in secure storage.
// No secret key is ever compiled into the app.
// ============================================================================

/// App display version. Keep in sync with pubspec.yaml.
const String kAppVersion = '0.8.0';

/// Supabase project URL (public).
const String kSupabaseUrl = 'https://tzkcgkdfykhhwvenfemc.supabase.co';

/// Supabase publishable API key (public, safe for client apps).
const String kSupabasePublishableKey =
    'sb_publishable_loG_BOlHDqGNVu5h7esccw_wI13GJR8';

/// Current Gemini Flash-Lite model for optional direct developer testing.
const String kDefaultGeminiModel = 'gemini-3.5-flash-lite';

final RegExp _geminiModelPattern = RegExp(r'^gemini-[a-zA-Z0-9.-]+$');

class AppConfig {
  const AppConfig({
    this.supabaseUrl = kSupabaseUrl,
    this.supabasePublishableKey = kSupabasePublishableKey,
    this.geminiModel = kDefaultGeminiModel,
  });

  final String supabaseUrl;
  final String supabasePublishableKey;
  final String geminiModel;

  /// True when the configured model name is safe to place in the Gemini URL.
  bool get geminiModelValid => _geminiModelPattern.hasMatch(geminiModel.trim());

  /// True when the Supabase URL is a usable HTTPS endpoint.
  bool get edgeEnabled {
    final uri = Uri.tryParse(supabaseUrl);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        supabasePublishableKey.trim().isNotEmpty;
  }

  /// Managed cloud AI endpoint hosted as a Supabase Edge Function.
  Uri get edgeChatUri {
    final base = supabaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base/functions/v1/ai-chat');
  }

  factory AppConfig.fromEnvironment() {
    const url = String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: kSupabaseUrl,
    );
    const key = String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: kSupabasePublishableKey,
    );
    const geminiModel = String.fromEnvironment(
      'GEMINI_MODEL',
      defaultValue: kDefaultGeminiModel,
    );
    return const AppConfig(
      supabaseUrl: url,
      supabasePublishableKey: key,
      geminiModel: geminiModel,
    );
  }
}
