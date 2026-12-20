// ============================================================================
// NeuroScript AI: Native Database Connection
// File: lib/data/database/connection/connection_native.dart
//
// Description:
//   Configures native SQLite/SQLCipher connection for Android and iOS
//   platforms. Enforces AES-256 encryption at rest with keys stored securely
//   via FlutterSecureStorage.
//
// Key Concepts:
//   - SQLite3MultipleCiphers (`sqlite3mc`) in SQLCipher Mode: Applies
//     `PRAGMA cipher = 'sqlcipher'` and a 256-bit AES key on every DB open.
//   - Platform Secure Storage: Uses `FlutterSecureStorage` for the generated
//     256-bit key. Physical hardware backing is NOT TESTED YET.
//   - Fail-Closed Security: Verifies `SELECT sqlite3mc_version()` and throws
//     `DatabaseEncryptionException` if encryption is inactive, preventing
//     accidental plaintext writes.
// ============================================================================

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Exception thrown when cryptographic key acquisition or database encryption fails.
class DatabaseEncryptionException implements Exception {
  final String message;
  final Object? cause;
  const DatabaseEncryptionException(this.message, [this.cause]);

  @override
  String toString() =>
      'DatabaseEncryptionException: $message${cause != null ? " (Cause: $cause)" : ""}';
}

/// Retrieves or securely generates a cryptographically random 256-bit AES key.
Future<String> getOrCreateEncryptionKey({
  FlutterSecureStorage? secureStorage,
  bool allowCreation = true,
}) async {
  final storage = secureStorage ?? const FlutterSecureStorage();
  try {
    String? key = await storage.read(key: 'neuroscript_master_aes_key');
    if (key == null || key.isEmpty) {
      if (!allowCreation) {
        throw const DatabaseEncryptionException(
          'The key for the existing study file is unavailable.',
        );
      }
      final random = Random.secure();
      final keyBytes = List<int>.generate(32, (_) => random.nextInt(256));
      key = base64Encode(keyBytes);
      await storage.write(key: 'neuroscript_master_aes_key', value: key);
    }
    return key;
  } on Exception catch (e) {
    throw DatabaseEncryptionException(
      'Failed to securely access or generate encryption key through FlutterSecureStorage.',
      e,
    );
  }
}

Future<File> encryptedDatabaseFile() async {
  final folder = await getApplicationDocumentsDirectory();
  return File(p.join(folder.path, 'neuroscript_encrypted.db'));
}

Future<void> removeEncryptedDatabase() async {
  final file = await encryptedDatabaseFile();
  for (final suffix in ['-shm', '-wal', '-journal', '']) {
    final target = File('${file.path}$suffix');
    if (await target.exists()) await target.delete();
  }
}

/// Opens the primary persistent encrypted database connection for native platforms.
QueryExecutor openConnection({String? overrideKey, File? overrideFile}) {
  return LazyDatabase(() async {
    final File file;
    if (overrideFile != null) {
      file = overrideFile;
    } else {
      file = await encryptedDatabaseFile();
    }

    final key =
        overrideKey ??
        await getOrCreateEncryptionKey(
          allowCreation: !await file.exists() || await file.length() == 0,
        );

    return NativeDatabase.createInBackground(
      file,
      setup: (rawDb) {
        // Enforce SQLCipher-compatible mode before setting key via SQLite3MultipleCiphers
        // Fail closed if cipher is not active (no swallowed exception)
        try {
          rawDb.execute("PRAGMA cipher = 'sqlcipher';");
          rawDb.execute("PRAGMA key = '$key';");
          final res = rawDb.select('SELECT sqlite3mc_version();');
          if (res.isEmpty ||
              res.first.values.isEmpty ||
              res.first.values.first == null ||
              res.first.values.first.toString().isEmpty) {
            throw const DatabaseEncryptionException(
              'SQLite3MultipleCiphers is not active on native SQLite handle. Failing closed.',
            );
          }
        } on DatabaseEncryptionException {
          rethrow;
        } on Exception catch (e) {
          throw DatabaseEncryptionException(
            'Failed to configure or verify SQLCipher/SQLite3MultipleCiphers encryption key on native SQLite handle.',
            e,
          );
        }
      },
    );
  });
}

/// Deletes the master encryption key through the secure-storage plugin.
Future<void> deleteDatabaseEncryptionKey({
  FlutterSecureStorage? secureStorage,
}) async {
  final storage = secureStorage ?? const FlutterSecureStorage();
  await storage.delete(key: 'neuroscript_master_aes_key');
}

/// Opens an isolated in-memory database connection for high-speed unit tests.
QueryExecutor openMemoryConnection() {
  return NativeDatabase.memory();
}
