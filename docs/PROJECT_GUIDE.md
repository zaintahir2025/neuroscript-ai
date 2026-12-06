# Project Guide: NeuroScript AI

This guide explains the current repository, how the app works, and what each tracked file is for. It follows the code in this checkout. If an older proposal or note describes a planned feature differently, use the implementation details here for the current app and use the proposal documents for the original plan.

## 1. What the project is

NeuroScript AI is a Flutter mobile study app for Android and iOS. The current implementation covers M1–M3:

- **M1 — Foundations:** Flutter app shell, navigation, profile choices, requirements, data contracts, and authored seed study units.
- **M2 — Offline study:** encrypted local database, seed import, flashcards, five-box Leitner review, concept maps, and progress views.
- **M3 — Capture and transcription:** camera/gallery image intake, Dart image preprocessing, on-device Google ML Kit text recognition, and editable OCR transcript.

The scan flow stores reviewed text and a SHA-256 duplicate-detection hash. It does not create lessons, flashcards, or concept maps from a newly scanned transcript. Existing study sets come from bundled JSON seeds. The proxy and Dart client exist as an M3 scaffold, but capture/review does not call the proxy. Later AI, semantic grounding, on-device models, and text-to-speech are not implemented.

The learner profiles change presentation and pacing choices; they are not diagnoses or treatment. No clinical result or real-world OCR accuracy level is claimed here.

## 2. How to follow the main flows

### First launch

1. `lib/main.dart` initializes Flutter, creates `AppDatabase`, installs it in the Riverpod root, and starts `NeuroScriptApp`.
2. `lib/core/routing/app_router.dart` opens `/splash`. The splash screen imports the three seed lessons idempotently and checks whether a profile has been selected.
3. A new installation goes through onboarding and profile selection. A returning installation opens the Library.

### Existing study material

1. `SeedImporter` reads `assets/seed/*.json` and writes each unique study unit to the encrypted database.
2. The Library displays the study units. A lesson can be opened, edited, reviewed, or opened as a concept map.
3. During flashcard review, `AppReviewRepository` loads the card and its progress. `LeitnerScheduler` advances a correct answer by one box and schedules it after 1, 3, 7, 14, or 30 days. An incorrect answer returns it to box 1 with a one-day interval. The daily queue defaults to 10 cards and uses a 5-card cap for the ADHD profile.

### Scanning a note

1. `CaptureScreen` takes up to five photos using the camera or imports them from the gallery.
2. `ImagePreprocessor` uses Flutter's `compute` mechanism to run pure-Dart image work away from the main UI isolate: resize to at most 1600 pixels, grayscale, contrast adjustment, light Gaussian blur, and a coarse-to-fine horizontal projection tilt estimate. Deskew is applied for a detected angle between 0.75° and 15°. Binarization is off by default.
3. `OcrService` calls Google ML Kit on Android/iOS. If the processed image yields no OCR lines, it retries with the original page bytes. It numbers non-empty recognized lines sequentially across pages.
4. `OcrReviewScreen` lets the learner edit, merge, reorder, add, or delete lines. It normalizes and hashes the text and stores the transcript if it is new.
5. The reviewed transcript and its hash are saved locally; the app returns to the Library.

### M3 proxy scaffold

The ASP.NET Core app exposes a health endpoint and a protected lesson endpoint. It applies a per-install rolling rate limit and request-size/content limits. The endpoint returns deterministic data from `MockLessonGenerator`; it does not call Gemini. The proxy does not persist request content. The UI does not invoke the endpoint.

## 3. App architecture and important concepts

| Part | Main files | What it does |
| --- | --- | --- |
| Screens | `lib/features/` | Onboarding, capture, OCR review, library, lesson, flashcard, concept map, progress, and settings interfaces. |
| Navigation | `lib/core/routing/app_router.dart` | Declares screen paths and redirects users who have not selected a profile. |
| State and dependency injection | `lib/features/providers.dart` | Exposes database, repositories, configuration, active profile, lesson lists, and metrics through Riverpod. Screens consume these providers directly; the project does not have a separate controllers directory. |
| Domain models | `lib/core/models/`, `lib/data/models/` | Profile enum, OCR transcript types, and serializable lesson/card/map data. |
| Data access | `lib/data/repositories/` | Abstract repository contracts and Drift-backed implementations for profiles, notes, lessons, and review state. |
| Persistence | `lib/data/database/` | Five Drift tables, migrations, native connection, encryption setup, and generated type-safe database code. |
| Services | `lib/services/` | Image preprocessing, OCR, seed import, Leitner scheduling, install ID, and proxy HTTP client. |
| Backend | `server/NeuroScriptProxy/` | M3 mock API, request validation, authentication, and rate limiting. |

### Local database

The five Drift tables are `UserProfiles`, `SourceNotes`, `Lessons`, `Flashcards`, and `ReviewProgress`. Their main relationships are `SourceNotes → Lessons → Flashcards → ReviewProgress`. Foreign-key enforcement is enabled. Lesson soft deletion uses `Lessons.isDeleted`; schema version 2 adds that column. Hard deletion cascades down to cards and review rows.

The native connection retrieves or creates a 32-byte random database key through `FlutterSecureStorage`, configures sqlite3mc in SQLCipher-compatible mode, sets the key, and checks the sqlite3mc library. It throws an error if configuration or verification fails instead of silently creating an unencrypted database. Unit/widget tests can use an in-memory database.

`SourceNotes.rawOcrText` contains the transcript after learner confirmation (so “raw” is the historical column name, not a promise that this is untouched OCR). `documentHash` is unique. The `groundingScore` and `verified` fields on flashcards are legacy-compatible schema columns and are not calculated or populated by M1–M3.

### Accessibility and presentation

`ProfileType` has ADHD, Dyslexia, and Autism values. `AppPalettes` and `AppTheme` supply colors and typography. Riverpod accessibility state controls text scaling, reduced motion, and high contrast at the app root. These UI accommodations have automated contrast/layout tests, but real-world learning impact is **NOT MEASURED YET**.

### Configuration and secrets

`AppConfig` reads `PROXY_URL`, `API_KEY`, and `ENABLE_CAPTURE` from Flutter compile-time defines. The server reads `NEUROSCRIPT_PROXY_API_KEY` from configuration/environment. The app does not call the proxy in its current flow. Never commit real secrets.

## 4. Running, building, and checking the project

### Flutter app

Requirements: Flutter `>=3.47.5`, Dart `^3.13.4`, and Android tooling or a macOS/Xcode setup for iOS. iOS native pod settings currently target 15.5.

```bash
flutter pub get
flutter run
flutter analyze
flutter test
flutter build apk --debug
```

Drift-generated code is checked into `lib/data/database/database.g.dart`. If you change Drift table declarations, regenerate it with:

```bash
dart run build_runner build --delete-conflicting-outputs
```

### Proxy server

Requirements: .NET 10 SDK.

```bash
dotnet build server/NeuroScriptProxy/NeuroScriptProxy.sln
dotnet test server/NeuroScriptProxy/NeuroScriptProxy.sln
dotnet run --project server/NeuroScriptProxy/NeuroScriptProxy.csproj
```

For Docker, copy `server/.env.example` to `server/.env`, replace the proxy-key placeholder, and run `docker compose --env-file server/.env -f server/docker-compose.yml up --build`. API contracts are in `docs/contracts/proxy-api.openapi.yaml` and `docs/contracts/lesson.schema.json`; `docs/API.md` describes endpoints and limits. The proxy is not required by the current mobile scan flow.

## 5. File-by-file guide

This index covers every tracked text/source file and groups repetitive binary resources by their filename pattern. Generated files and binary artwork cannot contain useful source comments; their purpose is explained here instead.

### Repository root and GitHub workflow

| File | Explanation |
| --- | --- |
| `README.md` | Project summary, current features, setup, limitations, and links to the detailed docs. |
| `AGENTS.md` | Repository-specific technical rules, scope, honesty requirements, and standard developer commands. |
| `CHANGELOG.md` | Human-readable record of project changes by version. |
| `CONTRIBUTING.md` | Rules and workflow for proposing and contributing code changes. |
| `SECURITY.md` | How to report a security issue and how security fixes are handled. |
| `LICENSE` | MIT license terms for use and distribution. |
| `CITATION.cff` | Citation metadata for academic references to this software. |
| `.editorconfig` | Shared whitespace and line-ending defaults for editors. |
| `.gitignore` | Files and generated folders Git should not track. |
| `.metadata` | Flutter tooling metadata describing the project and platform creation state. |
| `analysis_options.yaml` | Dart analyzer and lint configuration. |
| `pubspec.yaml` | Flutter package identity, SDK constraints, dependencies, native asset hook, and app assets. |
| `pubspec.lock` | Exact resolved Dart/Flutter dependency versions; generated by package resolution. |
| `.markdownlint.json` | Markdown style rule configuration. |
| `.markdown-link-check.json` | Link-check exclusions for Markdown validation. |
| `.vscode/settings.json` | Optional editor defaults, including the server solution and Flutter SDK setting. |
| `.github/workflows/ci.yml` | GitHub Actions jobs for Flutter and .NET checks. |
| `.github/PULL_REQUEST_TEMPLATE.md` | Checklist and structure for pull requests. |
| `.github/ISSUE_TEMPLATE/bug_report.yml` | Structured bug-report form. |
| `.github/ISSUE_TEMPLATE/feature_request.yml` | Structured feature-request form. |
| `.github/ISSUE_TEMPLATE/milestone_task.yml` | Form for tracking a proposal milestone task. |
| `.github/ISSUE_TEMPLATE/config.yml` | Enables/disables blank issues and lists issue-form contact links. |

### Flutter application source (`lib/`)

| File | Explanation |
| --- | --- |
| `lib/main.dart` | Initializes Flutter and launches the Riverpod-wrapped router app with profile-aware theme and accessibility scaling. |
| `lib/core/app_config.dart` | Reads compile-time app/proxy configuration. |
| `lib/core/document_hash.dart` | Normalizes confirmed transcript text and computes its SHA-256 duplicate key. |
| `lib/core/models/profile_type.dart` | Profile enum, display labels, descriptions, and parsing behavior. |
| `lib/core/routing/app_router.dart` | GoRouter routes, profile onboarding guard, route data loading, and screen construction. |
| `lib/core/theme/app_palettes.dart` | Profile palette color constants. |
| `lib/core/theme/app_theme.dart` | Builds Material 3 themes and text styles for each profile. |
| `lib/core/widgets/app_button.dart` | Reusable app button with shared loading/disabled presentation. |
| `lib/core/widgets/card_tile.dart` | Reusable visual card surface used in the study library. |
| `lib/core/widgets/progress_ring.dart` | Circular progress indicator widget for study metrics. |
| `lib/core/widgets/section_header.dart` | Reusable section title/header widget. |
| `lib/data/models/lesson_model.dart` | JSON-serializable study unit, metadata, concept map, nodes, edges, flashcards, and optional verification-question shapes. Some fields exist for the shared seed/proxy contract and are not used in the current capture flow. |
| `lib/data/models/ocr_models.dart` | Numbered OCR line and multi-page transcription result data types. |
| `lib/data/database/tables.dart` | Drift definitions for the five local tables and their foreign keys/defaults. |
| `lib/data/database/database.dart` | Drift database declaration, schema version/migration, foreign-key initialization, and clear-data operation. |
| `lib/data/database/database.g.dart` | Generated Drift SQL/data access code. Do not edit by hand; regenerate from `tables.dart`. |
| `lib/data/database/README.md` | Longer database implementation notes and security details. |
| `lib/data/database/connection/connection.dart` | Public export point for the native Drift connection implementation. |
| `lib/data/database/connection/connection_native.dart` | Native SQLite connection, secure key retrieval, SQLCipher-compatible mode activation, verification, and in-memory test connection. |
| `lib/data/repositories/repository_interfaces.dart` | Contracts for profile, note, lesson, and review storage, plus summary/result classes used by the UI. |
| `lib/data/repositories/app_repositories.dart` | Drift-backed repository implementations and review persistence logic. |
| `lib/features/providers.dart` | Riverpod providers connecting the app config, database, repositories, profile, library, metrics, and proxy scaffold. |
| `lib/features/onboarding/onboarding_screen.dart` | Welcome/privacy introduction screen. |
| `lib/features/onboarding/profile_select_screen.dart` | Lets the learner select an accessibility presentation profile. |
| `lib/features/splash/splash_screen.dart` | Imports seed units, reads profile state, and routes to onboarding or Library at startup. |
| `lib/features/library/library_screen.dart` | Main dashboard: study-unit cards, review counts, search/filter/sort, capture entry, progress/settings, and deleted-unit recovery. |
| `lib/features/capture/capture_screen.dart` | Camera/gallery intake, framing guide, multi-page capture, flash control, page strip, and transition to OCR review. |
| `lib/features/ocr_review/ocr_review_screen.dart` | Runs OCR review, lets the learner edit lines, and saves the confirmed transcript locally. |
| `lib/features/lesson/lesson_overview_screen.dart` | Displays a study unit, its cards, map entry, source information, and study actions. |
| `lib/features/lesson/edit_lesson_screen.dart` | Edits an existing study-unit title and flashcard questions/answers. |
| `lib/features/review/flashcard_review_screen.dart` | Flashcard flip/reveal and recall-result interaction for a review session. |
| `lib/features/concept_map/concept_map_screen.dart` | Draws and navigates a concept graph with pan/zoom and node source references. |
| `lib/features/common/where_is_this_from_sheet.dart` | Bottom sheet showing a card/node's source-line context. |
| `lib/features/progress/progress_screen.dart` | Shows review and mastery summary values derived from stored Leitner state. |
| `lib/features/settings/settings_screen.dart` | Profile/accessibility controls, app information, privacy details, and local data clearing. |
| `lib/services/image_preprocessor.dart` | Pure-Dart image resize, grayscale, contrast, smoothing, tilt estimate, optional deskew, and optional binarization in an isolate. |
| `lib/services/ocr_service.dart` | ML Kit adapter and multi-page OCR orchestration, fallback to original image, and 1-based line numbering. |
| `lib/services/seed_importer.dart` | Transactional, idempotent import of bundled study units into Drift. |
| `lib/services/leitner_scheduler.dart` | Pure-Dart 5-box scheduling, correct/incorrect transitions, daily queue, and metrics calculations. |
| `lib/services/install_id_service.dart` | Creates/persists a pseudonymous installation ID for the proxy client; falls back to memory if storage is unavailable. |
| `lib/services/proxy_service.dart` | HTTP client scaffold for proxy health and mock lesson endpoints; tested separately and not invoked by the current capture UI. |

### Backend (`server/`)

| File | Explanation |
| --- | --- |
| `server/NeuroScriptProxy/Program.cs` | ASP.NET Core entry point, middleware, health route, authenticated/rate-limited lesson route, input limits, and sanitized responses. |
| `server/NeuroScriptProxy/Models/LessonContracts.cs` | C# request, response, lesson, concept, card, and error DTOs matching the JSON contract. |
| `server/NeuroScriptProxy/Services/ILessonGenerator.cs` | Interface that allows the endpoint's response provider to be substituted. |
| `server/NeuroScriptProxy/Services/MockLessonGenerator.cs` | Deterministic mock lessons from input lines; no model/AI call. |
| `server/NeuroScriptProxy/Services/RateLimiter.cs` | In-memory rolling-window limit by install ID and retry-after calculation. |
| `server/NeuroScriptProxy/NeuroScriptProxy.csproj` | ASP.NET Core .NET 10 web project definition. |
| `server/NeuroScriptProxy/NeuroScriptProxy.sln` | Solution file for the proxy and its test project. |
| `server/NeuroScriptProxy/appsettings.json` | Base ASP.NET logging and allowed-origin configuration. |
| `server/NeuroScriptProxy/appsettings.Development.json` | Development-only server logging/configuration overrides. |
| `server/NeuroScriptProxy/Properties/launchSettings.json` | Local IDE/CLI launch profiles and development URLs. |
| `server/NeuroScriptProxy/NeuroScriptProxy.http` | Example HTTP requests for manual API exploration. |
| `server/NeuroScriptProxy/Dockerfile` | Container build/run instructions for the proxy service. |
| `server/NeuroScriptProxy.Tests/NeuroScriptProxy.Tests.csproj` | .NET test project and test dependencies. |
| `server/NeuroScriptProxy.Tests/ProxyEndpointTests.cs` | In-memory HTTP tests for health, auth, validation, and endpoint responses. |
| `server/NeuroScriptProxy.Tests/RateLimiterTests.cs` | Unit tests for rolling-window request limiting. |
| `server/.env.example` | Placeholder template for the local proxy key; contains no real credential. |
| `server/docker-compose.yml` | Local container orchestration for the standalone M3 proxy. |

### Tests

| File | Explanation |
| --- | --- |
| `test/widget_test.dart` | Smoke/widget tests for onboarding, profile, library, flashcard, concept map, lesson, splash, edit, and deleted views. |
| `test/golden_test.dart` | Screen rendering and layout checks at standard and enlarged text scale. |
| `test/theme_wcag_test.dart` | Color-contrast checks for the three profile palettes. |
| `test/scheduler_test.dart` | Leitner state transitions, queue ordering/caps, and metric calculations. |
| `test/repository_test.dart` | Repository persistence/query behavior using test databases. |
| `test/encryption_verification_test.dart` | Key-storage and encrypted database behavior, including fail-closed cases. |
| `test/cascade_delete_test.dart` | Foreign-key enforcement and parent/child cascade behavior. |
| `test/migration_test.dart` | Schema version and migration preservation checks. |
| `test/document_hash_test.dart` | SHA-256 normalization and duplicate-text behavior. |
| `test/seed_contract_test.dart` | Confirms seed files fit the lesson contract and contain expected references. |
| `test/seed_importer_test.dart` | Seed-import transaction and idempotency behavior. |
| `test/ocr_benchmark_test.dart` | CER/WER calculation helper tests; these do not measure real-device OCR accuracy. |
| `test/phase3_ocr_test.dart` | Image preprocessing and OCR orchestration tests with controllable recognizers. |
| `test/phase3_widget_test.dart` | Capture/gallery and OCR review widget interactions. |
| `test/phase3_proxy_test.dart` | Dart HTTP proxy client behavior using a test HTTP client. |
| `test/m3_complete_pipeline_test.dart` | M3 pieces tested with fixtures, including transcript review/storage; it does not mean the mobile UI currently generates lessons. |
| `test/router_guard_test.dart` | Profile-dependent navigation redirect tests. |
| `test/journey_test.dart` | Combined learner journey through onboarding and seeded offline study screens. |
| `integration_test/app_journey_test.dart` | Flutter integration-test entry point for an app journey on a configured device/emulator. |

### Documentation (`docs/`)

| File | Explanation |
| --- | --- |
| `docs/PROJECT_GUIDE.md` | This file: full architecture overview and tracked-file index. |
| `docs/README.md` | Index of project documents and their audiences. |
| `docs/ARCHITECTURE.md` | Current app layers, data flows, and mobile/proxy boundary. |
| `docs/DATA_MODEL.md` | Actual five-table schema, relationships, migration, and encryption notes. |
| `docs/API.md` | ASP.NET Core endpoint contract, limits, auth, and response behavior. |
| `docs/PRIVACY_AND_SECURITY.md` | Data boundaries, local encryption, key handling, and privacy limitations. |
| `docs/ACCESSIBILITY_DESIGN.md` | Profile design choices and accessibility verification notes. |
| `docs/USER_GUIDE.md` | Learner-facing walkthrough of features available in the current app. |
| `docs/DEVELOPMENT.md` | SDK setup, commands, and developer workflow. |
| `docs/TESTING.md` | Automated test organization and measured/unmeasured boundaries. |
| `docs/ROADMAP.md` | Proposal milestone targets and implementation status. |
| `docs/EVALUATION.md` | Requirement-to-code/test traceability and known verification gaps. |
| `docs/EXPERT_REVIEW.md` | Planned professional review process and status. |
| `docs/TECH_STACK.md` | Technology versions, current usage, and planned future packages. |
| `docs/DEVICE_VERIFICATION_MATRIX.md` | Device/platform verification record; untested items must stay marked. |
| `docs/FAQ.md` | Plain-language answers about app operation, privacy, and limits. |
| `docs/GLOSSARY.md` | Definitions of project terms and acronyms. |
| `docs/MANUAL_TODO.md` | Register of tasks that need manual/device or outside evaluation work. |
| `docs/requirements.md` | Formal system requirements reference. |
| `docs/personas.md` | Project's learner scenario/persona descriptions. |
| `docs/proposal/README.md` | Proposal metadata and six-milestone summary. |
| `docs/NeuroScript_AI_Milestone_Execution_Plan.pdf` | Frozen academic milestone execution plan referenced by the proposal. |
| `docs/schema.sql` | SQL-style reference schema, including planned/illustrative material; `tables.dart` is the runtime schema source. |
| `docs/contracts/lesson.schema.json` | JSON Schema for seed and proxy lesson data. |
| `docs/contracts/proxy-api.openapi.yaml` | OpenAPI description for the standalone M3 proxy. |
| `docs/diagrams/architecture.md` | Compact current mobile/backend component diagram. |
| `docs/diagrams/sequence_diagrams.md` | Current OCR/save flow and separate proxy request path diagrams. |
| `docs/diagrams/database_er.md` | Entity-relationship diagram for the actual local Drift tables. |
| `docs/adr/ADR-001-drift-orm.md` | Decision record for Drift as the typed SQLite ORM. |
| `docs/adr/ADR-002-riverpod-state-management.md` | Decision record for Riverpod state/dependency injection. |
| `docs/adr/ADR-003-leitner-srs-engine.md` | Decision record for five-box scheduling. |
| `docs/adr/ADR-004-sqlite3mc-encryption-migration.md` | Decision record for sqlite3mc SQLCipher-compatible encryption. |
| `docs/adr/ADR-005-pure-dart-image-preprocessing.md` | Decision record for pure-Dart image operations instead of a native OpenCV binding. |
| `docs/benchmarks/README.md` | Location/rules for evidence-backed performance measurements. |
| `docs/testdata/ocr/README.md` | Notes describing the OCR evaluation fixture set. |
| `docs/testdata/ocr/dataset.json` | OCR fixture metadata used by tests/evaluation helpers. |
| `docs/evaluation/NeuroScript_AI_Psychologist_Evaluation_Form.docx` | Draft professional evaluation form. |
| `docs/evaluation/NeuroScript_AI_Psychologist_Review_Form_Final.docx` | Final-formatted professional review instrument. |
| `docs/images/onboarding.png` | Onboarding screen image used in documentation. |
| `docs/images/profile_selection.png` | Profile selection screen image used in documentation. |
| `docs/images/library_adhd.png` | Library screenshot using the ADHD profile. |
| `docs/images/library_dyslexia.png` | Library screenshot using the Dyslexia profile. |
| `docs/images/library_autism.png` | Library screenshot using the Autism profile. |
| `docs/images/library_textscale_2x.png` | Library screenshot at enlarged text size. |
| `docs/images/capture_viewfinder.png` | Capture screen image used in the user guide. |
| `docs/images/ocr_review.png` | OCR line-review image used in the user guide. |
| `docs/images/lesson_overview.png` | Lesson overview image used in the user guide. |
| `docs/images/flashcard_review.png` | Flashcard review image used in the user guide. |
| `docs/images/concept_map.png` | Concept map image used in the user guide. |
| `docs/images/settings.png` | Settings image used in the user guide. |

### Design, bundled content, and platform files

| File or exact file group | Explanation |
| --- | --- |
| `design/README.md` | Explains the design artifact directory. |
| `design/wireframes.md` | Text wireframes and screen-flow design notes. |
| `design/design_tokens.json` | Machine-readable design tokens used as a design reference. |
| `assets/branding/app_logo.png` | Full app logo used by the project. |
| `assets/branding/app_icon_128.png` | 128-pixel app icon source asset. |
| `assets/branding/app_icon_512.png` | 512-pixel app icon source asset used by app screens. |
| `assets/seed/photosynthesis.json` | Seed study unit about photosynthesis. |
| `assets/seed/computer_architecture.json` | Seed study unit about CPU pipelines and memory hierarchy. |
| `assets/seed/algorithms.json` | Seed study unit about binary search and divide-and-conquer. |
| `android/app/src/main/AndroidManifest.xml` | Android app identity, platform permissions, and Flutter activity declaration. |
| `android/app/src/debug/AndroidManifest.xml` | Debug-only Android manifest additions used by Flutter tooling. |
| `android/app/src/profile/AndroidManifest.xml` | Profile-build Android manifest additions used by Flutter tooling. |
| `android/app/src/main/kotlin/com/example/neuro_script/MainActivity.kt` | Native Android host activity that embeds the Flutter app. |
| `android/app/build.gradle.kts` | Android app SDK/build variants, Flutter plugin, package ID, and signing. |
| `android/build.gradle.kts` | Shared Android Gradle project configuration. |
| `android/settings.gradle.kts` | Loads Gradle plugins and includes the app module. |
| `android/gradle.properties` | Gradle memory and AndroidX settings. |
| `android/gradle/wrapper/gradle-wrapper.properties` | Pinned Gradle distribution used by the wrapper. |
| `android/app/proguard-rules.pro` | R8/ProGuard rules for release shrinking and native plugin compatibility. |
| `android/.gitignore` | Android-specific generated-file exclusions. |
| `android/app/src/main/res/values/colors.xml` | Android launcher/background color resources. |
| `android/app/src/main/res/values/styles.xml` | Android light-mode startup window theme. |
| `android/app/src/main/res/values-night/styles.xml` | Android dark-mode startup window theme. |
| `android/app/src/main/res/drawable/launch_background.xml` | Default launch background drawable. |
| `android/app/src/main/res/drawable-v21/launch_background.xml` | API 21+ launch background variant. |
| `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` | Adaptive launcher icon definition for API 26+. |
| `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml` | Round adaptive launcher icon definition for API 26+. |
| `android/app/src/main/res/mipmap-mdpi/ic_launcher.png`, `ic_launcher_foreground.png`, `ic_launcher_round.png` | Launcher icon layers at medium pixel density. |
| `android/app/src/main/res/mipmap-hdpi/ic_launcher.png`, `ic_launcher_foreground.png`, `ic_launcher_round.png` | Launcher icon layers at high pixel density. |
| `android/app/src/main/res/mipmap-xhdpi/ic_launcher.png`, `ic_launcher_foreground.png`, `ic_launcher_round.png` | Launcher icon layers at extra-high pixel density. |
| `android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png`, `ic_launcher_foreground.png`, `ic_launcher_round.png` | Launcher icon layers at extra-extra-high pixel density. |
| `android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png`, `ic_launcher_foreground.png`, `ic_launcher_round.png` | Launcher icon layers at extra-extra-extra-high pixel density. |
| `ios/Podfile` | CocoaPods configuration and iOS native dependency deployment target. |
| `ios/Flutter/Debug.xcconfig` | Xcode settings imported for debug Flutter builds. |
| `ios/Flutter/Release.xcconfig` | Xcode settings imported for release Flutter builds. |
| `ios/Flutter/AppFrameworkInfo.plist` | Metadata for the embedded Flutter iOS framework. |
| `ios/Runner.xcodeproj/project.pbxproj` | Xcode project targets, build settings, files, and deployment settings. |
| `ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme` | Shared Xcode build/run/test scheme. |
| `ios/Runner.xcodeproj/project.xcworkspace/contents.xcworkspacedata` | Workspace reference for the Xcode project. |
| `ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist` | Xcode workspace validation preference. |
| `ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings` | Xcode workspace-specific build settings. |
| `ios/Runner.xcworkspace/contents.xcworkspacedata` | CocoaPods-managed workspace project references. |
| `ios/Runner.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist` | Xcode workspace validation preference. |
| `ios/Runner.xcworkspace/xcshareddata/WorkspaceSettings.xcsettings` | Xcode workspace build settings. |
| `ios/Runner/AppDelegate.swift` | iOS application delegate and Flutter plugin registration. |
| `ios/Runner/SceneDelegate.swift` | iOS window scene host for the Flutter view controller. |
| `ios/Runner/Info.plist` | iOS app metadata and permission-use descriptions. |
| `ios/Runner/Runner-Bridging-Header.h` | Objective-C/Swift bridge header for the Runner target. |
| `ios/Runner/Base.lproj/Main.storyboard` | Main iOS storyboard / Flutter view-controller launch surface. |
| `ios/Runner/Base.lproj/LaunchScreen.storyboard` | Native launch screen storyboard. |
| `ios/RunnerTests/RunnerTests.swift` | Minimal Xcode Runner test target. Most app logic is tested by Flutter tests. |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json` | Maps iOS app icon sizes/scales to the icon images. |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/{20,29,40,50,57,58,60,72,76,80,87,100,1024,114,120,144,152,167,180}.png` | iOS home-screen, settings, notification, and store app icon raster variants at the sizes named in the asset catalog. |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/Contents.json` | Maps launch-image scale factors to PNG files. |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png` | 1x native iOS launch image. |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@2x.png` | 2x native iOS launch image. |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png` | 3x native iOS launch image. |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md` | Asset-catalog note for the launch images. |
| `ios/.gitignore` | iOS-specific generated-file exclusions. |

## 6. Useful reading order

1. This guide for the current implementation and file map.
2. [USER_GUIDE.md](USER_GUIDE.md) to understand the learner-facing screens.
3. [ARCHITECTURE.md](ARCHITECTURE.md) and [DATA_MODEL.md](DATA_MODEL.md) for application structure and storage.
4. [API.md](API.md) and `docs/contracts/` for the separate proxy scaffold.
5. [DEVELOPMENT.md](DEVELOPMENT.md) and [TESTING.md](TESTING.md) to build and check changes.
6. [ROADMAP.md](ROADMAP.md) and the frozen proposal for later milestone goals.
