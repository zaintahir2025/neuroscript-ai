# ADR-001: Drift for Local Relational Persistence

## Status

Accepted

## Date

2026-10-28

## Context

The mobile learning assistant stores study profiles, confirmed note transcripts, lessons, flashcards, and review progress locally. These records have relationships and deletion rules, and the project uses SQLite for persistence.

## Decision

Use Drift as the Dart ORM. Table declarations are in `lib/data/database/tables.dart`; database setup and migrations are in `lib/data/database/database.dart`. The native connection configures sqlite3mc in SQLCipher-compatible mode and obtains its key through `FlutterSecureStorage`.

The current schema has five tables: `UserProfiles`, `SourceNotes`, `Lessons`, `Flashcards`, and `ReviewProgress`. Foreign-key relationships and migrations are described in [DATA_MODEL.md](../DATA_MODEL.md). Generated database code is maintained in `database.g.dart`.

## Consequences

Drift provides typed Dart query APIs and supports the repository's foreign-key relationships and transactions. Changes to table definitions require generated code to be updated. Tests can use an in-memory database; those tests do not verify key storage or encrypted files on a physical device. See [DEVICE_VERIFICATION_MATRIX.md](../DEVICE_VERIFICATION_MATRIX.md).

## Alternatives considered

The project selected a relational database layer because notes, lessons, flashcards, and review state have explicit relationships. Other persistence libraries were not selected for this implementation; this decision does not claim they are unsuitable for all Flutter apps.
