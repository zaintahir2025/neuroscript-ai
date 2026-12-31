// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/ai_settings_service.dart
//
// User-controlled cloud AI settings. The optional personal Gemini API key and
// the explicit cloud-processing consent are stored in FlutterSecureStorage on
// the device only. No key is compiled into the APK or written to logs.
// ============================================================================

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Immutable view of the user's cloud AI choices.
class CloudAiSettings {
  const CloudAiSettings({
    this.apiKey,
    this.cloudConsent = false,
    this.offlineOnly = false,
  });

  /// Personal Gemini API key, or null when none is saved.
  final String? apiKey;

  /// True only after the learner explicitly allowed cloud processing.
  final bool cloudConsent;

  /// When true, the app never calls cloud AI (Edge Function or Gemini).
  final bool offlineOnly;

  bool get hasApiKey => apiKey != null && apiKey!.trim().isNotEmpty;

  /// Cloud calls need both explicit consent and offline-only turned off.
  bool get cloudAllowed => cloudConsent && !offlineOnly;

  /// Never include the key in diagnostic output.
  @override
  String toString() =>
      'CloudAiSettings(hasApiKey: $hasApiKey, cloudConsent: $cloudConsent, '
      'offlineOnly: $offlineOnly)';
}

/// Small storage seam so settings can be tested without platform channels.
abstract interface class SecretVault {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecretVault implements SecretVault {
  const FlutterSecretVault([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class AiSettingsService {
  AiSettingsService({SecretVault? vault})
    : _vault = vault ?? const FlutterSecretVault();

  static const String geminiKeyName = 'neuroscript_gemini_api_key';
  static const String consentKeyName = 'neuroscript_cloud_consent';
  static const String offlineOnlyKeyName = 'neuroscript_offline_only';

  final SecretVault _vault;

  Future<CloudAiSettings> load() async {
    final key = await _read(geminiKeyName);
    final consent = await _read(consentKeyName) == 'true';
    final offlineOnly = await _read(offlineOnlyKeyName) == 'true';
    final cleanKey = key != null && isValidApiKey(key) ? key.trim() : null;
    return CloudAiSettings(
      apiKey: cleanKey,
      cloudConsent: consent,
      offlineOnly: offlineOnly,
    );
  }

  /// Saves a personal Gemini key. Throws [FormatException] with a short,
  /// user-safe message when the value is clearly malformed.
  Future<void> saveApiKey(String raw) async {
    final key = raw.trim();
    if (!isValidApiKey(key)) {
      throw const FormatException(
        'Enter a valid Gemini API key. It should be one line, at least 20 characters.',
      );
    }
    await _vault.write(geminiKeyName, key);
  }

  Future<void> clearApiKey() => _vault.delete(geminiKeyName);

  Future<void> setCloudConsent(bool allowed) async {
    await _vault.write(consentKeyName, allowed ? 'true' : 'false');
    if (allowed) {
      // Turning cloud processing on is an explicit choice to leave offline-only.
      await _vault.write(offlineOnlyKeyName, 'false');
    }
  }

  Future<void> setOfflineOnly(bool offlineOnly) async {
    await _vault.write(offlineOnlyKeyName, offlineOnly ? 'true' : 'false');
    if (offlineOnly) {
      // Keep the stored choice, but never call the cloud while offline-only.
      await _vault.write(consentKeyName, 'false');
    }
  }

  Future<String?> _read(String key) async {
    try {
      return await _vault.read(key);
    } on Object {
      return null;
    }
  }

  static bool isValidApiKey(String value) {
    final key = value.trim();
    if (key.length < 20 || key.length > 300) return false;
    if (RegExp(r'\s').hasMatch(key)) return false;
    if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(key)) return false;
    return true;
  }
}
