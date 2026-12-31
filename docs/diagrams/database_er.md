# Database Diagram

Date: 2026-12-31. Version 0.8.0.

## Local encrypted database (Drift, schema version 4)

```mermaid
erDiagram
    USER_PROFILES {
        int id PK
        text profile_type
        text theme_settings
        datetime created_at
    }
    ACCOUNT_PROFILES {
        text owner_id PK
        text display_name
        text email
        text education_level
        text grade_or_semester
        text subjects_json
        text learning_goals
        text preferred_language
        text explanation_style
        datetime updated_at
    }
    CHAT_SESSIONS {
        uuid session_id PK
        text owner_id
        text title
        text profile
        datetime created_at
        datetime updated_at
        datetime deleted_at
    }
    CHAT_MESSAGES {
        uuid message_id PK
        uuid session_id FK
        text role
        text content
        text attachments_json
        text answer_source
        datetime created_at
    }
    NOTES {
        uuid note_id PK
        text owner_id
        text title
        text content
        text source
        datetime created_at
        datetime updated_at
        datetime deleted_at
    }
    STUDY_SETS {
        uuid set_id PK
        text owner_id
        text type
        text title
        text payload_json
        text source
        datetime created_at
        datetime updated_at
        datetime deleted_at
    }
    CHAT_SESSIONS ||--o{ CHAT_MESSAGES : contains
```

See [DATA_MODEL.md](../DATA_MODEL.md) for column descriptions and encryption details.

## Cloud database (Supabase Postgres, RLS on all user tables)

```mermaid
erDiagram
    AUTH_USERS ||--|| PROFILES : owns
    AUTH_USERS ||--|| LEARNING_PREFERENCES : owns
    AUTH_USERS ||--|| ACCESSIBILITY_SETTINGS : owns
    AUTH_USERS ||--o{ NOTES : owns
    AUTH_USERS ||--o{ STUDY_SETS : owns
    AUTH_USERS ||--o{ CHAT_SESSIONS : owns
    AUTH_USERS ||--o{ AI_RATE_LIMITS : limited_by
    CHAT_SESSIONS ||--o{ CHAT_MESSAGES : contains
    CHAT_MESSAGES }o--|| AUTH_USERS : owned_by
    AI_RATE_LIMITS {
        uuid user_id PK
        timestamptz window_start PK
        int count
    }
```

`ai_rate_limits` has no client grants; only the security-definer function `consume_ai_rate_limit()` (migration 0003) reads and writes it. The Edge Function `ai-chat` has no database tables of its own.
