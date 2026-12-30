// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/data/database/database.dart
//
// Encrypted local database for chat history. The native connection uses
// SQLite3MultipleCiphers in SQLCipher mode and fails closed when the cipher is
// not active. Tests may supply an in-memory executor.
// ============================================================================

import 'package:drift/drift.dart';

import 'connection/connection.dart';
import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(tables: [UserProfiles, ChatSessions, ChatMessages])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : _usesAppFile = executor == null,
      super(executor ?? openConnection());

  AppDatabase.memory([QueryExecutor? executor])
    : _usesAppFile = false,
      super(executor ?? openMemoryConnection());

  final bool _usesAppFile;

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      // Older study-library tables are no longer used. Chat tables are new.
      if (from < 3) {
        await m.createTable(chatSessions);
        await m.createTable(chatMessages);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Delete chat history and preferences, then remove the local key file.
  Future<void> clearAllData({dynamic secureStorage}) async {
    await transaction(() async {
      await delete(chatMessages).go();
      await delete(chatSessions).go();
      await delete(userProfiles).go();
    });
    if (_usesAppFile) {
      await close();
      await removeEncryptedDatabase();
    }
    await deleteDatabaseEncryptionKey(secureStorage: secureStorage);
  }
}
