# Local Data Model

Date: 2026-12-31. The current app uses Drift with encrypted local SQLite (`lib/data/database/tables.dart`, `database.dart`, `connection_native.dart`). Schema version is 3.

## Tables

```mermaid
erDiagram
  USER_PROFILES {
    integer id PK
    text profileType
    text themeSettings
    datetime createdAt
  }
  CHAT_SESSIONS {
    integer id PK
    text title
    datetime createdAt
    datetime updatedAt
  }
  CHAT_MESSAGES {
    integer id PK
    integer sessionId FK
    text role
    text content
    text attachmentJson
    datetime createdAt
  }
  CHAT_SESSIONS ||--o{ CHAT_MESSAGES : contains
```

- `UserProfiles`: selected profile name (`general`, `adhd`, `dyslexia`, `autism`) and `themeSettings` JSON. Current saved keys: `scale`, `lineHeight`, `spacing`, `motion`, `contrast`, `ruler`, `focus`, `language`. Missing/old keys load with safe defaults.
- `ChatSessions`: one row per conversation, with title and timestamps.
- `ChatMessages`: role (`user`/`assistant`), text content, optional attachment metadata/title, and timestamp. Deleting a session cascades to its messages.

Older versions had additional local study tables. They are kept in migration history so existing installs do not lose data; the current chat UI only uses profiles, sessions and messages. The database key is a 32-byte random value stored in `FlutterSecureStorage`; the DB opens only after sqlite3mc accepts the SQLCipher-compatible configuration.

## Migrations and deletion

Drift migrations move older databases to version 3 without dropping user rows. `clearAllData()` deletes rows, closes/removes the database file and removes the stored key. Automated repository tests use in-memory SQLite. Migration from a real old encrypted device database and key-store behavior are NOT TESTED YET on a physical device.

## Backend data

The ASP.NET Core proxy has no database and stores no chat sessions or notes. Its rate limiter keeps short-lived counters in process memory only.
