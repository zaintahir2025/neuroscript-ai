// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/install_id_service.dart
//
// Pseudonymous install ID for proxy rate limits. No personal data is stored.
// ============================================================================

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

class InstallIdService {
  static const String storageKey = 'neuroscript_device_install_id';
  static String? _cachedMemoryId;

  static Future<String> getOrCreateInstallId({
    FlutterSecureStorage? secureStorage,
  }) async {
    if (_cachedMemoryId != null) return _cachedMemoryId!;
    final storage = secureStorage ?? const FlutterSecureStorage();
    try {
      final existing = await storage
          .read(key: storageKey)
          .timeout(const Duration(milliseconds: 300), onTimeout: () => null);
      if (existing != null && existing.trim().isNotEmpty) {
        _cachedMemoryId = existing.trim();
        return _cachedMemoryId!;
      }
      final generated = 'inst_${const Uuid().v4()}';
      await storage
          .write(key: storageKey, value: generated)
          .timeout(const Duration(milliseconds: 300), onTimeout: () {});
      _cachedMemoryId = generated;
      return generated;
    } on Object {
      _cachedMemoryId ??= 'inst_mem_${const Uuid().v4()}';
      return _cachedMemoryId!;
    }
  }

  static void resetCache() => _cachedMemoryId = null;
}
