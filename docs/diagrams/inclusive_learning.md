# Inclusive Learning Architecture Diagrams

Date: 2026-12-31. These diagrams show the current implemented system.

## 1. Overall system architecture

```mermaid
flowchart LR
  Learner[Learner] --> App[Flutter app: chat, notes, settings]
  App --> Prefs[Accessibility preferences + profile preset]
  App --> DB[(Encrypted local SQLite)]
  App --> OCR[On-device ML Kit OCR / PDF text]
  App --> Chat[AiChatService]
  Chat --> Gemini[Gemini direct or ASP.NET Core proxy]
  Chat --> Qwen[On-device Qwen3 0.6B via llamadart]
  Chat --> Coach[Rule-based OfflineStudyCoach]
  Gemini --> Proxy[ASP.NET Core proxy]
  Proxy --> GeminiAPI[Gemini API]
  Proxy --> SourceCheck[SourceSupport lexical guard]
```

## 2. Accessible learning workflow

```mermaid
flowchart TD
  A[Open app] --> B{First use?}
  B -- yes --> C[Consent and choose profile: General / ADHD / Dyslexia / Autism]
  B -- no --> D[Chat screen]
  C --> D
  D --> E[Adjust reading prefs: size, line/letter spacing, ruler, focus, contrast, motion]
  E --> F[Type, paste, or attach PDF/photo]
  F --> G[On-device text extraction and review]
  G --> H[Send to AI service]
  H --> I[Reply label: Gemini / server / on-device model / on-device coach]
  I --> J[Read, read aloud, or continue studying]
```

## 3. Personalized presentation preferences

```mermaid
flowchart LR
  Profile[Profile preset] --> Theme[Palette and base typography]
  Prefs[Independent preferences] --> Theme
  Prefs --> Chat[Chat reply rendering: line height, letter spacing]
  Prefs --> Ruler[Reading ruler overlay]
  Prefs --> Focus[Focus mode hides extra prompts]
  Prefs --> Motion[Reduced motion]
  Prefs --> Contrast[Stronger outlines]
  Theme --> UI[All screens]
```

## 4. Hybrid AI routing

```mermaid
flowchart TD
  Req[Study request] --> Online{Online AI configured?}
  Online -- yes --> Try[Try Gemini direct or proxy with timeout]
  Try -- success --> Reply[Return reply with source label]
  Try -- failure / quota / offline --> Local{English reply and local Qwen ready?}
  Online -- no --> Local
  Local -- yes --> Qwen[Run on-device Qwen with deadline]
  Qwen -- success --> Reply
  Qwen -- unavailable / timeout / memory gate --> Coach[Rule-based OfflineStudyCoach]
  Local -- no --> Coach
  Coach --> Reply
```

## 5. Offline Qwen inference

```mermaid
sequenceDiagram
  participant Chat as AiChatService
  participant LLM as LocalLlm
  participant Store as Private app storage
  participant Engine as llamadart llama.cpp

  Chat->>LLM: generate(prompt)
  LLM->>Store: Check model size and SHA-256
  alt Model missing
    LLM->>Store: Download Qwen3 0.6B from pinned HTTPS source to .part
    LLM->>Store: Verify size and hash, then rename
  end
  LLM->>LLM: Check free memory and single inference lock
  LLM->>Engine: Load model and generate with deadline
  Engine-->>LLM: Text or timeout
  LLM-->>Chat: Reply text (source: local) or error
```

## 6. OCR and study-material generation

```mermaid
flowchart TD
  Camera[Camera or gallery / PDF] --> Prep[Pure Dart preprocessing in isolate]
  Prep --> OCR[Google ML Kit OCR on device]
  OCR --> Review[Editable transcript with line numbers]
  Review --> Save[Save transcript to encrypted DB after consent]
  Save --> Chat[AiChatService]
  Chat --> Materials[Breakdown, flashcards, mind map, quiz]
```

## 7. Source-grounding pipeline

```mermaid
flowchart TD
  Lines[Numbered source lines] --> Prompt[Grounded Gemini prompt with line numbers]
  Prompt --> Raw[Raw generated lesson JSON]
  Raw --> Schema[Schema and citation-range validation]
  Schema --> Lexical[SourceSupport: at least one content word shared with cited lines]
  Lexical -- pass --> Accept[Accept lesson / node / card]
  Lexical -- fail --> Reject[Reject and require regeneration]
  Reject --> Raw
```

## 8. Backend components

```mermaid
flowchart LR
  Client[Flutter client] --> Endpoints[Minimal API endpoints: chat, lesson, health]
  Endpoints --> Guard[ProxyGuard: API key, install/network limits]
  Endpoints --> Problems[ProblemResults RFC 7807]
  Endpoints --> ChatSvc[ChatService]
  Endpoints --> LessonGen[GeminiLessonGenerator / Mock]
  ChatSvc --> Gemini[Gemini API]
  LessonGen --> Gemini
  LessonGen --> SourceSupport[SourceSupport lexical check]
  Endpoints --> Logs[Metadata-only audit log]
```

## 9. Database architecture

```mermaid
erDiagram
  USER_PROFILES {
    int id PK
    string profile_type
    string theme_settings
  }
  CHAT_SESSIONS {
    int id PK
    string title
    datetime created_at
    datetime updated_at
  }
  CHAT_MESSAGES {
    int id PK
    int session_id FK
    string role
    string content
    string attachments
  }
  CHAT_SESSIONS ||--o{ CHAT_MESSAGES : contains
```

Personal study data stays in the encrypted local SQLite database; the backend is stateless and stores no chat history.
