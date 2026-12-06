# Local Database Guide

This page explains the database used by the current Android/iOS app. The authoritative table definitions are in `tables.dart`; the generated Drift implementation is `database.g.dart`. For the full project flow and all files, see [PROJECT_GUIDE.md](../../../docs/PROJECT_GUIDE.md). For detailed columns and relationships, see [DATA_MODEL.md](../../../docs/DATA_MODEL.md).

## What is stored

The Drift database contains five tables:

1. `UserProfiles`: selected profile and a JSON settings slot.
2. `SourceNotes`: confirmed transcript text and a unique SHA-256 hash.
3. `Lessons`: existing study-unit title, concept-map JSON, source metadata, and soft-delete status.
4. `Flashcards`: card question/answer and source-line references. Grounding-related columns are legacy compatibility fields, unused by M1–M3.
5. `ReviewProgress`: Leitner box, interval, due date, last review, and correct-answer streak.

The bundled seed study units populate the local study experience. When a learner confirms an OCR transcript, the app stores the transcript in `SourceNotes`. It does not create a `Lesson` or any flashcards from that transcript in the current scope.

## How encrypted storage opens

`database.dart` defines `AppDatabase`, schema version 2, its v1-to-v2 migration (`Lessons.isDeleted`), foreign-key initialization, and `clearAllData()`.

On Android and iOS, `connection/connection_native.dart`:

1. Reads the key `neuroscript_master_aes_key` through `FlutterSecureStorage`. If missing, it creates 32 random bytes and stores their Base64 value.
2. Opens the database file `neuroscript_encrypted.db` in app documents storage.
3. Configures sqlite3mc with `PRAGMA cipher = 'sqlcipher'` and `PRAGMA key`.
4. Checks `sqlite3mc_version()` and throws `DatabaseEncryptionException` if encryption setup cannot be verified.

This is a fail-closed setup: code does not intentionally fall back to a plaintext database if cipher initialization fails. The physical keychain/keystore behavior has not been checked on a handset: **NOT TESTED YET**. Flutter unit tests use `AppDatabase.memory()` and do not represent encrypted on-disk storage.

## Repositories and transactions

`repository_interfaces.dart` defines interfaces used by screens/providers. `app_repositories.dart` contains Drift-backed implementations:

- `AppProfileRepository` reads and writes the selected profile.
- `AppNoteRepository` looks up the transcript hash and inserts new confirmed text when it is not already present.
- `AppLessonRepository` reads/updates seed or existing study units and manages soft deletion. Saving a lesson and its cards/review rows uses a transaction.
- `AppReviewRepository` loads review items and stores Leitner outcomes.

`SeedImporter` loads the three bundled JSON files transactionally and checks document hashes so repeating the import does not insert duplicates.

## Deletion and clearing

Soft-deleting a lesson sets `isDeleted` so it can be restored. Permanently deleting a lesson relies on foreign-key cascades to remove its cards and review state. Deleting a source note cascades to lessons and their children. `clearAllData()` removes all five tables in a transaction and then deletes the stored database key.

## Related tests

- `test/encryption_verification_test.dart`: encryption setup and fail-closed behavior.
- `test/cascade_delete_test.dart`: foreign-key configuration and cascades.
- `test/migration_test.dart`: schema upgrade behavior.
- `test/repository_test.dart`: repository reads and writes.
- `test/seed_importer_test.dart`: import and repeat-import behavior.
