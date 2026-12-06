# Local Data Model

This page documents the Drift tables in `lib/data/database/tables.dart`. The mobile app stores data in SQLite through Drift. On Android and iOS, the native connection configures sqlite3mc in SQLCipher-compatible mode before opening the database. The schema contains five tables and is currently at version 2.

## Relationship diagram

```mermaid
erDiagram
  USER_PROFILES {
    integer id PK
    text profileType
    text themeSettings
    datetime createdAt
  }
  SOURCE_NOTES {
    text noteId PK
    text rawOcrText
    text documentHash UK
    datetime createdAt
  }
  LESSONS {
    text lessonId PK
    text noteId FK
    text title
    text conceptMapJson
    text promptVersion
    text source
    datetime createdAt
    boolean isDeleted
  }
  FLASHCARDS {
    text cardId PK
    text lessonId FK
    text question
    text answer
    text sourceLineReference
    real groundingScore "legacy nullable"
    boolean verified "legacy compatibility"
  }
  REVIEW_PROGRESS {
    integer progressId PK
    text cardId FK
    integer box
    integer spacedRepetitionInterval
    datetime nextReviewDate
    datetime lastReviewedAt
    integer consecutiveCorrect
  }
  SOURCE_NOTES ||--o{ LESSONS : "has zero or more study units"
  LESSONS ||--o{ FLASHCARDS : contains
  FLASHCARDS ||--o{ REVIEW_PROGRESS : tracks
```

`UserProfiles` stores the selected learner profile. It is not connected to notes by a foreign key; the current app assumes one learner profile per local installation. Source notes, lessons, cards, and review state are separate records connected by foreign keys. SQLite foreign-key enforcement is enabled when Drift opens the database. Deleting a parent record cascades to its children.

## Table meanings

### `UserProfiles`

- `id`: auto-incrementing integer primary key.
- `profileType`: selected profile name (`adhd`, `dyslexia`, or `autism`).
- `themeSettings`: JSON text reserved for settings, defaulting to `{}`.
- `createdAt`: insertion timestamp.

### `SourceNotes`

- `noteId`: text primary key.
- `rawOcrText`: the transcript after the learner reviews and confirms it. Despite the column name, it is the confirmed text, not an untouched ML Kit result.
- `documentHash`: unique SHA-256 hash of normalized text. Normalization lowercases text, trims lines, collapses whitespace, and removes blank lines before hashing.
- `createdAt`: insertion timestamp.

The OCR review screen checks the hash before saving. A duplicate confirmed transcript is not inserted a second time. This table does not automatically create a lesson or flashcards.

### `Lessons`

- `lessonId`: text primary key.
- `noteId`: foreign key to `SourceNotes.noteId`, cascading on hard deletion.
- `title`: study-unit name.
- `conceptMapJson`: serialized nodes and edges for the concept map screen.
- `promptVersion`: text metadata with default `v1`; it is not evidence of AI generation.
- `source`: provenance label such as `seed` or `mock`; the schema can store other labels for compatibility.
- `createdAt`: insertion timestamp.
- `isDeleted`: soft-delete flag added in schema version 2. Soft deletion keeps the row available for restore; permanent deletion removes it and its children.

The three bundled units in `assets/seed/` populate lessons, flashcards, source notes, and initial review rows. The current scanner does not create a `Lessons` row when it saves a transcript.

### `Flashcards`

- `cardId`: text primary key.
- `lessonId`: foreign key to `Lessons.lessonId`, cascading on hard deletion.
- `question` and `answer`: the front and back of the active-recall card.
- `sourceLineReference`: JSON text array of 1-based line numbers for the unit's source text.
- `groundingScore`: nullable compatibility field. M1–M3 does not calculate or populate it.
- `verified`: compatibility flag defaulting to false. M1–M3 does not run a grounding verifier.

### `ReviewProgress`

- `progressId`: auto-incrementing integer primary key.
- `cardId`: foreign key to `Flashcards.cardId`, cascading on hard deletion.
- `box`: current Leitner box, initially 1.
- `spacedRepetitionInterval`: interval in days: 1, 3, 7, 14, or 30.
- `nextReviewDate`: date/time when the card is due.
- `lastReviewedAt`: most recent review time, nullable until the first answer.
- `consecutiveCorrect`: count of consecutive correct answers.

## Encryption and migrations

`lib/data/database/connection/connection_native.dart` reads or creates a 32-byte random key and stores its Base64 value in `FlutterSecureStorage`. It applies `PRAGMA cipher = 'sqlcipher'` and `PRAGMA key`, then checks `sqlite3mc_version()`. If configuration or verification fails, it throws `DatabaseEncryptionException`; it does not continue by creating a plain database.

`lib/data/database/database.dart` defines the Drift database, enables foreign keys, and owns migrations. Version 2 adds `Lessons.isDeleted`. `clearAllData()` removes database rows and then removes the stored database key. The tests in `test/encryption_verification_test.dart`, `test/cascade_delete_test.dart`, and `test/migration_test.dart` cover these behaviors.

## Proxy data

The ASP.NET Core proxy does not connect to this database. Its rate limiter keeps request timestamps in memory; the service code does not implement a persistent request-log store. See [API.md](API.md) for the separate proxy request contract.
