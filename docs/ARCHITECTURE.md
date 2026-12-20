# System Architecture

This document describes the current Android/iOS app and ASP.NET Core proxy. The app includes local study, capture and OCR, a Study assistant with chat, read-aloud, dictation and self-paced practice, and optional Android offline passage selection. Semantic grounding verification and model-generated offline lessons are not implemented.

## Runtime boundaries

The Flutter app performs local study, capture, image preprocessing, OCR, transcript review, transcript storage, read-aloud and dictation. The ASP.NET Core proxy can be run and tested separately. It defaults to a deterministic mock provider; when `LESSON_PROVIDER=gemini` is set with server-side credentials, it calls Gemini for lesson generation and tutor replies. The app calls the proxy only after explicit consent in configured builds. The optional Android offline mode runs a local Qwen2.5 0.5B model through `llamadart` to select one supporting passage line.

## Mobile application layers

```mermaid
flowchart TB
  Screens[Flutter screens in lib/features] --> Providers[Riverpod providers in features/providers.dart]
  Providers --> Repos[Repository interfaces and Drift implementations]
  Repos --> DB[Drift AppDatabase]
  DB --> SQLite[sqlite3mc encrypted SQLite]
  DB --> SecureStorage[FlutterSecureStorage key]
  Screens --> Capture[Camera and image_picker]
  Capture --> Prep[ImagePreprocessor in compute isolate]
  Prep --> OCR[OcrService and Google ML Kit]
  OCR --> Review[Editable numbered transcript]
  Review --> Notes[AppNoteRepository]
  Notes --> DB
  DB --> Seeds[Bundled M2 study units]
  DB --> Scheduler[LeitnerScheduler]
  DB --> Maps[ConceptMapModel and ConceptMapScreen]
  Reader[Saved scans] -. consent .-> ProxyClient[ProxyService] --> Proxy[ASP.NET Core M3 proxy]
  Proxy --> Mock[MockLessonGenerator]
```

### Presentation and state

`lib/main.dart` initializes Flutter, provides the Drift database through Riverpod, and builds `MaterialApp.router`. `lib/core/routing/app_router.dart` defines GoRouter paths and redirects first-time users through onboarding and profile selection. `lib/features/providers.dart` supplies repositories, the database, configuration, active profile, library data, metrics, and accessibility state. Screens watch providers and call repository methods; there is no separate controller directory in this implementation.

### Persistence

`lib/data/database/tables.dart` defines five tables: `UserProfiles`, `SourceNotes`, `Lessons`, `Flashcards`, and `ReviewProgress`. Drift generates the typed database implementation in `database.g.dart`. The database schema is at version 2; its v1-to-v2 migration adds the lesson `isDeleted` flag. Foreign keys cascade from source note to lessons, lesson to cards, and card to review state.

On Android and iOS, `connection_native.dart` obtains a 32-byte key from `FlutterSecureStorage`, selects sqlite3mc's SQLCipher-compatible mode, sets the key, and checks that sqlite3mc is active. Failure to configure or verify encryption throws an error rather than silently opening a plain database. In-memory SQLite is used by tests.

`SourceNotes` stores the reviewed transcript and its normalized SHA-256 document hash. A matching hash prevents saving duplicate transcripts. Bundled JSON study units are imported idempotently at startup; those seed lessons provide existing flashcards and concept maps for the M2 study experience.

### Capture and OCR flow

```mermaid
sequenceDiagram
  actor Learner
  participant UI as CaptureScreen
  participant Prep as ImagePreprocessor
  participant OCR as OcrService / ML Kit
  participant Review as OcrReviewScreen
  participant Hash as DocumentHash
  participant Repo as AppNoteRepository
  participant DB as Encrypted Drift database

  Learner->>UI: Capture or select up to five images
  UI->>Prep: Send image bytes to compute isolate
  Prep-->>UI: Return processed image bytes
  UI->>OCR: Recognize text on-device
  OCR-->>Review: Return ordered lines with 1-based numbers
  Learner->>Review: Edit, merge, reorder, add, or delete lines
  Learner->>Review: Confirm transcript
  Review->>Hash: Normalize text and compute SHA-256
  Review->>Repo: Check hash, save only if new
  Repo->>DB: Store confirmed transcript and hash
```

If preprocessing fails for a page, the capture flow can pass the original image to OCR. If OCR detects no lines on the processed page, `OcrService` retries that page's original bytes. The line editor lets the learner check OCR output before saving. Confirmation stores the transcript; it does not generate a lesson or create flashcards. Current study sets come from bundled seed JSON files or study data already in the database.

### Study flow

`SeedImporter` loads the three files in `assets/seed/` once per unique source hash. The Library lists study units. A lesson can be opened as a preview, edited, reviewed as flashcards, shown as a concept map, or opened in the Study assistant. The `LeitnerScheduler` moves a correct card up one of five boxes and schedules the matching interval (1, 3, 7, 14, or 30 days); an incorrect answer resets it to box 1 for one day. The review route applies the daily queue limit: five cards for the ADHD profile and ten by default for the other profiles. The Study assistant keeps conversation in memory only; read-aloud uses device speech and dictation uses the device speech service after consent.

The lesson JSON model includes source-line references. The UI can display those references beside seeded study material. Grounding-score and verification columns are legacy database compatibility fields; M1–M3 does not calculate them.

## Proxy service

`server/NeuroScriptProxy/Program.cs` exposes `GET /health` and `POST /api/v1/lessons/generate`. The generation endpoint checks the server API key, applies per-install rate limiting, limits request size and line count, validates required input, and delegates to `MockLessonGenerator` or `GeminiLessonGenerator`. Each response follows the lesson contract or, for `mode: tutor`, the tutor reply shape. The server logs request metadata and does not persist notes or cards. Saved scans and OCR review can invoke `ProxyService` after confirmation and consent. The client checks the response and saves the lesson, cards and review rows transactionally.

## Main folders

- `lib/core/`: app configuration, profile type, navigation, theme, and reusable widgets.
- `lib/data/`: serializable models, Drift schema/connection, and repository interfaces/implementations.
- `lib/features/`: screens organized by user task (onboarding, library, capture, OCR review, lessons, review, concept map, progress, and settings).
- `lib/services/`: OCR, image processing, seed import, document deduplication support, proxy client, install ID, and Leitner scheduling.
- `assets/branding/`: app logo and icon artwork.
- `assets/seed/`: three lesson-contract JSON files loaded for offline study.
- `server/NeuroScriptProxy/`: M3 ASP.NET Core API and mock provider.
- `server/NeuroScriptProxy.Tests/`: proxy endpoint and rate-limiter tests.
- `test/`: Dart unit, widget, schema, persistence, and journey tests.
- `integration_test/`: Flutter integration journey entry point.
- `android/` and `ios/`: native app wrappers and platform resources.
- `docs/`: setup instructions, requirements, contracts, architecture decisions, evaluation material, and guides.

See the [documentation index](README.md) for related engineering documents and [DATA_MODEL.md](DATA_MODEL.md) for table details.
