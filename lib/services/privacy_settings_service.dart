// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/privacy_settings_service.dart
//
// Separate privacy choices that are stored on the device only. Chat history
// sync to the cloud is off until the learner turns it on here. Cloud chat
// consent (AiSettingsService) and cloud data sync consent stay separate.
// ============================================================================

import 'ai_settings_service.dart';

class PrivacySettingsService {
  PrivacySettingsService({SecretVault? vault})
    : _vault = vault ?? const FlutterSecretVault();

  /// Secure storage key for the chat history sync choice.
  static const String chatSyncKeyName = 'neuroscript_sync_chat_history';

  final SecretVault _vault;

  /// True only when the learner chose to sync chat history to their account.
  Future<bool> chatSyncEnabled() async {
    try {
      return await _vault.read(chatSyncKeyName) == 'true';
    } on Object {
      return false;
    }
  }

  Future<void> setChatSyncEnabled(bool enabled) async {
    await _vault.write(chatSyncKeyName, enabled ? 'true' : 'false');
  }
}
