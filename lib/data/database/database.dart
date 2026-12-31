// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/data/database/database.dart
//
// Encrypted local database for chat history, notes and study sets. The native
// connection uses SQLite3MultipleCiphers in SQLCipher mode and fails closed
// when the cipher is not active. Tests may supply an in-memory executor.
// ============================================================================

import 'package:drift/drift.dart';

import 'connection/connection.dart';
import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    UserProfiles,
    AccountProfiles,
    ChatSessions,
    ChatMessages,
    Notes,
    StudySets,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : _usesAppFile = executor == null,
      super(executor ?? openConnection());

  AppDatabase.memory([QueryExecutor? executor])
    : _usesAppFile = false,
      super(executor ?? openMemoryConnection());

  final bool _usesAppFile;

  @override
  int get schemaVersion => 4;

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
      if (from < 4) {
        await m.createTable(accountProfiles);
        await m.createTable(notes);
        await m.createTable(studySets);
        await m.addColumn(chatSessions, chatSessions.ownerId);
        await m.addColumn(chatSessions, chatSessions.deletedAt);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Delete all local data, then remove the local key file.
  Future<void> clearAllData({dynamic secureStorage}) async {
    await transaction(() async {
      await delete(chatMessages).go();
      await delete(chatSessions).go();
      await delete(notes).go();
      await delete(studySets).go();
      await delete(accountProfiles).go();
      await delete(userProfiles).go();
    });
    if (_usesAppFile) {
      await close();
      await removeEncryptedDatabase();
    }
    await deleteDatabaseEncryptionKey(secureStorage: secureStorage);
  }

  /// Delete only the data owned by one account (or the local guest).
  Future<void> clearOwnerData(String ownerId) async {
    await transaction(() async {
      final sessions = await (select(
        chatSessions,
      )..where((t) => t.ownerId.equals(ownerId))).get();
      for (final session in sessions) {
        await (delete(
          chatMessages,
        )..where((m) => m.sessionId.equals(session.sessionId))).go();
      }
      await (delete(
        chatSessions,
      )..where((t) => t.ownerId.equals(ownerId))).go();
      await (delete(notes)..where((t) => t.ownerId.equals(ownerId))).go();
      await (delete(studySets)..where((t) => t.ownerId.equals(ownerId))).go();
      await (delete(
        accountProfiles,
      )..where((t) => t.ownerId.equals(ownerId))).go();
    });
  }
}
