# Database Relationship Diagram

The diagram below reflects the five tables defined in `lib/data/database/tables.dart`. There is no proxy database or `PENDING_JOBS` table in the current M1–M3 runtime. See [DATA_MODEL.md](../DATA_MODEL.md) for column descriptions and encryption details.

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
  SOURCE_NOTES ||--o{ LESSONS : parent
  LESSONS ||--o{ FLASHCARDS : contains
  FLASHCARDS ||--o{ REVIEW_PROGRESS : tracks
```
