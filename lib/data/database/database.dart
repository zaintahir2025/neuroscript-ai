// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: lib/data/database/database.dart
//
// Description:
//   Drift schema, migration policy, and data-clearing operation for Android
//   and iOS. The native database connection is encrypted; tests may supply an
//   in-memory database executor.
//
// Key Concepts:
//   - SQLCipher-Compatible Encryption: Secures the native database on-device.
//   - Foreign Key Cascades: Enforces `PRAGMA foreign_keys = ON` in the connection
//     hook so that data hierarchy cleanups remain perfectly synchronized.
//   - Drift Migrations: Schema version 2 adds the lesson soft-delete column.
// ============================================================================

import 'package:drift/drift.dart';

import 'connection/connection.dart';
import 'tables.dart';

part 'database.g.dart';

/// Central Drift database instance managing local encrypted persistence.
@DriftDatabase(
  tables: [UserProfiles, SourceNotes, Lessons, Flashcards, ReviewProgress],
)
class AppDatabase extends _$AppDatabase {
  /// Default constructor opening the encrypted database in app storage.
  AppDatabase([QueryExecutor? executor])
    : _usesAppFile = executor == null,
      super(executor ?? openConnection());

  /// In-memory constructor utilized for high-speed, isolated automated unit tests.
  AppDatabase.memory([QueryExecutor? executor])
    : _usesAppFile = false,
      super(executor ?? openMemoryConnection());

  final bool _usesAppFile;

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      // Create all tables on initial database instantiation
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(lessons, lessons.isDeleted);
      }
    },
    beforeOpen: (details) async {
      // Explicitly activate SQLite foreign key enforcement
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Delete records, then retire the app database before removing its key.
  /// Triggered via Settings -> "Clear All Study Data" with user confirmation.
  Future<void> clearAllData({dynamic secureStorage}) async {
    await transaction(() async {
      await delete(reviewProgress).go();
      await delete(flashcards).go();
      await delete(lessons).go();
      await delete(sourceNotes).go();
      await delete(userProfiles).go();
    });
    if (_usesAppFile) {
      await close();
      await removeEncryptedDatabase();
    }
    await deleteDatabaseEncryptionKey(secureStorage: secureStorage);
  }
}
