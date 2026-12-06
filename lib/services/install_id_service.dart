// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: lib/services/install_id_service.dart
//
// Description:
//   Pseudonymous installation identifier used by the proxy client for
//   per-install rate limiting. If secure storage is unavailable, the service
//   falls back to an in-memory ID that will not survive an app restart.
//
// Key Concepts:
//   - Pseudonymous Device Identity: Generates a UUIDv4 via `package:uuid`
//     without collecting PII (no email, phone, or hardware serials).
//   - Secure Persistence: Attempts to store the ID through `FlutterSecureStorage`.
// ============================================================================

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

class InstallIdService {
  static const String storageKey = 'neuroscript_device_install_id';
  static String? _cachedMemoryId;

  /// Retrieves the existing device install ID or generates a fresh cryptographically
  /// secure UUID v4, attempting to persist it through platform secure storage.
  static Future<String> getOrCreateInstallId({
    FlutterSecureStorage? secureStorage,
  }) async {
    if (_cachedMemoryId != null) {
      return _cachedMemoryId!;
    }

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
      // In environments where secure storage is unavailable (e.g. headless unit tests),
      // fallback to a volatile memory identifier.
      _cachedMemoryId ??= 'inst_mem_${const Uuid().v4()}';
      return _cachedMemoryId!;
    }
  }

  /// Clears the in-memory cache (primarily for unit test isolation).
  static void resetCache() {
    _cachedMemoryId = null;
  }
}
