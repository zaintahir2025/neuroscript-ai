# Changelog

All notable changes to the **NeuroScript AI** project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [0.8.1] - 2026-01-01

- Sync reliability: fixed pushed/pulled counters (pulls were counted as pushes), added a single-flight guard so sync jobs never overlap, bounded retries with exponential backoff for temporary network errors, paginated and incremental pulls, and a stored last-sync time shown on Profile.
- Sync triggers: quiet automatic sync after note, study set, profile and study-session changes, on sign-in and on app resume. Deletes and renames now bump `updated_at` so tombstones and edits are picked up by incremental sync.
- Privacy split: chat history sync is now opt-in and off by default (Settings > Account and sync > Sync chat history). Notes, study sets and preferences sync without it.
- Gemini age terms: Gemini API Additional Terms (effective 2026-03-23) require API users to be 18+ and forbid apps likely used by under-18s. Release builds now keep cloud AI off by default (`CLOUD_AI_ADULT_EVALUATION` dart-define only for supervised adult-only evaluation builds). The on-device Qwen model and the rule-based coach remain available.
- Version 0.8.1+8001. Hosted Supabase: migrations 0001-0004 applied, `ai-chat` Edge Function deployed and verified live with a temporary signed-in account (one message 200, 429 after 20 requests, temp account deleted).

## [0.8.0] - 2026-12-31

- Navigation restructured to Home, AI Chat, Study Library and Profile. Settings is reachable from Home, Profile and AI setup. Bottom navigation stays visible at 200% text size.
- Interactive learning tools added: flashcard player (explicit reveal, next/previous, shuffle, read-aloud, review-later marks), short-answer quiz (attempt before model answer, self-check, last check saved) and mind map (visual tree plus accessible outline and read-aloud). Assistant replies with sections open these tools directly or save them to the Library.
- Study Library added: search/filter, create/edit/delete notes, import PDF or photo with on-device OCR, read-aloud, study set lists and empty states. New Drift schema version 4 adds `account_profiles`, `notes`, `study_sets`; chat sessions gain `owner_id` and soft delete.
- Auth wired: sign in, sign up, password reset, email change, sign out, guest continue, friendly error messages and duplicate-submit protection. New Profile and Edit Profile screens.
- Per-account local data isolation via owner ids. Guest data (`local`) and signed-in user data stay separate.
- Account deletion now calls the security-definer `delete_my_account()` RPC and clears that account's local data. Migration 0002 adds `study_sets`, stricter chat message RLS, revokes anon table grants, adds size checks and indexes.
- Cloud sync added for profile details, learning preferences, accessibility settings, notes, study sets, chats and messages. Pull-before-push with `updated_at` last-write-wins; personal keys and model files excluded.
- AI Setup sheet added to chat, Home and first-time guidance with direct offline model download, settings link and skip option. Home dashboard shows real data only.
- Read-aloud coordination so only one passage speaks at a time; read-aloud now on notes, flashcards and mind maps.
- Approved backend migration (ADR-007): cloud AI now uses the Supabase Edge Function `supabase/functions/ai-chat/index.ts` with signed-in session JWT, input limits, durable per-user rate limiting (`0003_ai_rate_limit_and_grants.sql`), server-side `GEMINI_API_KEY` secret and stable error codes. `AppConfig` now holds the Supabase URL, publishable key and Edge Function URL; the .NET proxy configuration, install-id header and proxy client path were removed. Optional personal Gemini key path remains for eligible testing.
- Removed the ASP.NET Core `server/` tree, Azure deployment workflow and old helper scripts from `main`. Preserved for academic traceability at branch `archive/aspnet-core` and tag `archive-aspnet-core-0.7.0` (commit `e425560`). Proposal PDF and midterm plan are unchanged.
- Architecture, tech stack, diagrams, ADR-006/ADR-007, API, deployment, privacy/security and traceability docs updated for the approved Supabase architecture.
- Removed dead `profile_sync_service.dart` and `install_id_service.dart`.
- Version 0.8.0+8000. Checks: `flutter analyze --no-pub` clean; 54 Flutter tests passed. Deno type check of the Edge Function runs in CI (not run locally). Hosted migrations 0002/0003, Edge Function deployment, live auth/sync/Edge AI/account deletion and device checks NOT TESTED YET. Earlier .NET backend results (93 passed, 1 skipped) are historical for the archived branch.

## [0.7.0] - 2026-12-31

- Secure cloud AI: removed the build-time Gemini key from `AppConfig`; direct Gemini now uses a personal key stored in `FlutterSecureStorage` with explicit consent, offline-only mode, masked display and removal. Proxy path remains preferred. Circuit breaker, connectivity checks, bounded retries, Retry-After handling, and safety-blocked replies that never fall back.
- On-device Qwen manager: pinned Hugging Face revision/size/SHA-256, resumable HTTP Range download with progress/speed/pause/cancel/retry, partial-file handling, import verification, remove, storage/memory checks, single download job, no silent or first-inference auto-download. Qwen inference is single-flight with timeout and cancellation; English only; Roman Urdu/Urdu use the rule-based coach.
- Orchestration order: proxy/direct Gemini (with consent) → Qwen (English) → deterministic coach. Safety blocks do not fall back.
- Settings and onboarding: Online AI consent/key management and diagnostics; Offline AI status/progress/download/resume/verify/remove/import; offline AI explanation in onboarding and profile setup.
- Backend: default model changed to `gemini-3.5-flash-lite`; shared Gemini error mapping; updated prompts; chat max output tokens 2048; safe error codes.
- Verification: `flutter analyze` clean; 36 Flutter tests passed; backend 93 passed, 1 skipped (live Gemini); live guarded backend Gemini lesson test passed (TEST_LIVE_GEMINI=1). Universal release APK built: 64,280,584 bytes, SHA-256 `57faf08fef0bab42c8d07bb739999da292586187702c3caf4e243364cc8e8b4d`; no API keys or proxy credentials found in APK; installed and launched on Android 14 emulator (API 34) with network on and off. Backend deployment remains blocked (no Azure credentials/secrets/CLI login); production signing keystore unavailable (debug signing fallback). Physical-device Qwen download/inference, camera OCR, TTS/STT, iOS, and Qwen download UI flow are NOT TESTED YET. APK is debug-signed.

## [0.6.0] - 2026-12-31

- Final distribution release: version 0.6.0, version code 6000, single universal release APK (arm64-v8a, armeabi-v7a, x86_64) at `apk/NeuroScript.apk`, 64,088,892 bytes, SHA-256 `1c7dd61ad6c3ce0963c0e3d51d7b5260504789c4b3be1c339941b684eb7786b7`. Built with no API keys or proxy credentials. Published on GitHub Releases; the APK is no longer tracked in source control.
- Repository cleanup: removed unused MiniLM/ONNX Runtime Android path (`NoteSimilarity.kt`, `minilm-vocab.txt`, 23 MB model asset, ONNX dependency, unused method channels), removed unused `mocktail` dev dependency, removed obsolete dev scripts and duplicate/outdated docs. Existing Android application ID `ai.neuroscript.app` kept.
- Documentation updated for the inclusive school/college/university scope with screenshots from the running emulator build, exact verification evidence, security audit and device limits. Backend prompt no longer sends disability category labels.
- Verification: `flutter analyze` clean; 34 Flutter tests passed; backend 89 passed, 1 skipped (live Gemini), coverage 87.67% lines / 71.08% branches; no vulnerable NuGet packages; APK signature and metadata checked; emulator fresh install, onboarding, offline coach reply and in-place update from tracked 0.4.2 APK checked. Physical-phone Qwen download/inference, camera OCR, TTS/STT, keystore and iOS remain NOT TESTED YET. APK is debug-signed (no release keystore configured).
- Earlier unreleased changes below (profile general, spacing/ruler/focus mode, source-support guard, backend hardening, download-on-demand Qwen) are included in 0.6.0.

## [Unreleased]

- Inclusive learning update (2026-12-31): added `ProfileType.general` (neutral palette/theme, default onboarding choice) so learners can use the app without selecting a disability category. Added independent accessibility preferences stored with any profile: line spacing 1.3-2.0, letter spacing 0-2.0, reading ruler overlay with chat app-bar toggle, and focus mode hiding quick prompts/suggestion cards. Settings now shows sliders, switches and an updated preview. Onboarding/About/prompt wording now covers learners at school, college and university. Backend prompt no longer contains a disability label (style instructions only). Added conservative lexical source-support validation in `SourceSupport.cs` for generated lesson nodes/cards. Flutter tests 34 passed, backend tests 89 passed/1 skipped, analyze clean; release APK rebuilt (59,988,768 bytes, SHA-256 `89463209a292ad985717e2cf592a03417157a327df381f7397fa66011dd54b47`). Physical-device/visual checks NOT TESTED YET. Added `THIRD_PARTY_NOTICES.md`, `REPOSITORY_INTEGRATION_REPORT.md`, `docs/diagrams/inclusive_learning.md` and evidence `docs/evidence/20261231-inclusive-learning-verification.txt`. Note: older entries below describe features/files that are no longer in the current simplified worktree.
- Backend hardening and modularization: endpoints split into `Endpoints/`, shared auth/install-ID helpers in `Security/ProxyGuard.cs`, RFC 7807 helpers in `Http/ProblemResults.cs`. Chat now shares per-network/per-install limits, `X-RateLimit-*`/`Retry-After` headers and metadata-only audit logs with lesson generation. Gemini chat gained bounded pre-delivery retries, `Retry-After` handling, 429/503/5xx/safety/empty/malformed mapping and timeout handling. Added central error middleware, `X-Correlation-ID`, `/health/live`, `/health/ready`, explicit 256 KB body rejection and server-header suppression. Backend tests: 83 passed, 1 skipped (live Gemini); line coverage 87.44%, branch 70%; NuGet scan found no vulnerable packages. Local mock load test: 0% errors up to 100 concurrent requests (see `docs/PERFORMANCE_REPORT.md`). Live Gemini, production deployment and multi-instance limits are NOT TESTED.
- APK lighter: Qwen3 0.6B model (396,705,472 bytes) is now downloaded on first local use and checked by size and SHA-256 instead of being bundled. `apk/NeuroScript.apk` reduced from 456,681,697 bytes to 59,987,736 bytes. First download needs internet; later offline inference does not. Download flow is NOT TESTED YET on a suitable device.
- Chat helper now uses the bundled Qwen3 0.6B Instruct model (Q4_K_M, 397 MB) as the fallback between online AI and the rule-based study coach. The order is Gemini direct or proxy, then `LocalLlm` (`source: 'local'`), then `OfflineStudyCoach` (`source: 'offline'`). The local model is used for English replies, also when no online AI is configured or the phone is offline. The reply shows the label `NeuroScript AI · On-device model`; a notice explains when online AI failed or reached its limit. On an Android 14 x86_64 emulator (4 GB RAM), the copy worked and English notes got an English breakdown. Qwen3 0.6B did not follow Roman Urdu or Urdu in emulator tests: it replied in English or in the wrong script with five prompt styles. Roman Urdu and Urdu replies now use the rule-based `OfflineStudyCoach` (`source: 'offline'`) directly, which keeps the selected language. If online AI failed, the notice says the on-device model answers in English only. Emulator checks after this change: Roman Urdu and Urdu replies matched the selected language. Physical-device copy, inference speed, reply quality and low-memory fallback are NOT TESTED YET. Evidence log: `docs/evidence/20261229-emulator-qwen.txt`.
- Fixed the first-start copy race and start bug: `LocalLlm.prepare()` now shares one copy job between the start-up copy and the chat fallback, and `MainActivity.kt` writes a `.part` file, then renames it into place. `installModel` now calls `start()` on its copy thread; without it the copy never ran. On the Android 14 x86_64 emulator, the 396,705,472-byte model copy took 8.6-10.9 s with no `.part` file left, and three concurrent `prepare()` calls were safe. Host tests and analyzer pass; phone behavior is NOT TESTED YET.
- Updated the single public APK package `apk/NeuroScript.apk` (0.5.0+5000, ARM64 release, contains Qwen3 0.6B GGUF and `libllama.so`). Phone install is NOT TESTED YET.
- Local model trial: Gemma 3 1B Instruct Q4_K_M (806 MB) was tested on the emulator and did not finish a reply within 4 or 6 minute timeouts (coach fallback worked each time). It was removed; Qwen3 0.6B stays the bundled local model (2 threads, 4096 context, 800 tokens, 4-minute timeout). Re-test: English local reply in 83 s, 357 chars. Evidence: `docs/evidence/20261229-emulator-qwen.txt`.
- Student-friendly prompt tune: AI instructions now ask for short sentences (about 12 words), simple common words, one idea per line, no filler, no blame, and one small next step. The local Qwen reply uses a shorter English-only prompt, 800 max tokens (was 1200), and falls back to the coach after a 4-minute timeout. Emulator check: 4 GB AVD English reply 288 chars in 106 s (earlier long prompt: 892 chars in 191 s); 2 GB AVD used the coach in 0.9 s. Evidence: `docs/evidence/20261229-emulator-qwen.txt`.
- Current private Android build: 4023 (0.4.13, ARM64, 459,674,125 bytes). It contains a Gemini API key and must not be published. Evidence log: `docs/evidence/20261225-chat-ui-apk-4023.txt`.
- Offline model switched from Qwen2.5 0.5B to Qwen3 0.6B Instruct (Q4_K_M, 397 MB, down from 491 MB). The old model file is removed from private storage after the new copy.
- MiniLM note comparison model (23 MB) is now bundled in the APK and copied on first use. The separate download was removed.
- Build 4023 (0.4.13) adds a chat-style look: tutor avatar and speech bubbles in the study assistant, a chat-style prompt bar on Home and on the lesson overview, and rounded prompt buttons. Build 4022 (0.4.12) includes the study assistant redesign from build 4021.
- Study assistant questions now fall back automatically to the installed on-device model when Gemini cannot be reached. The reply is labelled Possible match and notes that Gemini was not reached. Hints and grading stay online.
- Failed online lesson creation now falls back to local rule-based cards and shows a message.
- The offline model download now uses a pinned Hugging Face revision, follows only HTTPS redirects, checks the exact byte size, and rejects insecure or oversized downloads.
- Added host tests for the fallback behavior, redirect checks and model source pin.
- Added on-device grounding validator v1 (lexical containment plus number, formula and name check) for Gemini-generated cards and nodes. Rejected items are not saved and appear in a removed-items dialog; accepted cards store their score and show a Verified badge. Thresholds are starting values and NOT CALIBRATED YET.
- Added an app-wide guarded startup (`runZonedGuarded`, error presenter and friendly error widget).
- Backend hardening (ASP.NET Core .NET 10 only, no stack change): per-network rate limit that survives install-ID rotation, bounded limiter keys, response security headers with `Cache-Control: no-store`, 60-second request timeout, and safe Gemini error mapping for upstream 429 (`RATE_LIMITED` with `Retry-After`) and safety blocks (`CONTENT_BLOCKED`). Added server tests for these paths.

## [0.4.2] - December M4/M5 (build 4012)

- Added the public Android release package `apk/NeuroScript.apk` (0.4.2, build 4012) for local study, OCR, review and on-device assistant practice without a proxy credential. The private Wi-Fi APK stays excluded from version control.
- Updated the app version label, About dialog and proxy client version to 0.4.2.
- Fixed low-contrast title and action icons on the dark scan screen.
- Clarified Study assistant text when the Gemini proxy is not configured.
- Updated requirement notes for the capture-to-generation flow.

## [0.4.1] - December M4/M5 (build 4011)

- Added the Study assistant with consent-based questions, hints and answer checks through the proxy.
- Added read aloud with pause and speed controls, plus user-initiated voice dictation.
- Added optional Android offline passage selection using llamadart with Qwen2.5 0.5B.
- Added the optional Gemini lesson provider on the server; the default provider remains mock.
- Added tutor error responses and metadata-only audit logging on the proxy.
- Fixed Delete All Data so the cached profile is cleared and onboarding appears again.
- Applied the profile-based daily review queue limit and made generated note and lesson IDs collision-resistant.
- Aligned documentation with the implemented features and the evidence logs in `docs/evidence/`.
- Refreshed the visual theme, shared component styles, onboarding, library banner, study assistant chat, flashcard, progress and splash screens.
- Replaced the app icon and branding assets, including Android launcher and adaptive foreground icons, Android splash background, and iOS icons and launch images.

## [0.3.1] - December M3

- Added Saved scans, page cropping and rotation, cleaned page previews, and persistent reading preferences.
- Added optional, consent-based mock lesson creation with source checks and a loopback integration test.
- Updated reset handling to retire the encrypted app file before deleting its key.
- Aligned iOS deployment settings at 15.5. iOS 14 remains an unmet target.
- Consolidated the Android classroom package at `apk/NeuroScript.apk` (version code 4005).

## [0.3.0] - 2026-11-19

### Milestone 3 Release & Tech Stack Alignment (`v0.3.0-m3`)

#### Optical Acquisition & Isolate Image Preprocessing

* **Optical Document Capture (FR-01):** Implemented camera viewfinder with rectangular framing guide, flash toggle, and multi-page capture counter (up to 5 pages). Added gallery image picker for importing existing lecture photos.
* **Background Isolate Pipeline (FR-02):** Built pure-Dart background isolate image preprocessor (`lib/services/image_preprocessor.dart`) performing bounded resizing (max 1600px), continuous grayscale luminance gradient preservation, CLAHE dynamic contrast boost, Gaussian smoothing, and projection variance deskew. Binarization remains OFF by default to preserve CNN edge features. Authored [docs/adr/ADR-005-pure-dart-image-preprocessing.md](docs/adr/ADR-005-pure-dart-image-preprocessing.md).
* **On-Device OCR Engine (FR-03):** Integrated Google ML Kit Text Recognition (`google_mlkit_text_recognition 1.0.3`) as the sole OCR engine. Pruned deprecated Tesseract.js, `ocr_web_bridge.dart`, `ocr_web_stub.dart`, and client-side Gemini vision remnants.
* **1-Based Line Transcription Editor (FR-04):** Built full-screen line editor assigning deterministic 1-based line identifiers (`L1`, `L2`, ...) with inline typo editing, line merging, insertion, deletion, and SHA-256 deduplication.

#### Backend Proxy Gateway (.NET 10 LTS)

* **.NET 10 LTS Upgrade:** Upgraded backend proxy project, Dockerfile, and CI workflow to .NET 10.0 LTS.
* **Gemini Cloud Compiler (M4A, historical prototype):** A Gemini proxy provider was prototyped in this release and has since been removed from the current M1–M3 worktree. M4 remains planned in the project roadmap.
* **Startup & Security Hardening:** Service fails startup in production if keys are missing. Enforced HTTPS redirection, HSTS, and restricted CORS origins (never `AllowAnyOrigin`).
* **Rate Limiting & Problem Details:** Added a 20 requests per minute sliding-window limiter with structured error responses and `Retry-After` headers.

#### Platform & Stack Alignment

* **Target Platforms:** Removed non-mobile platform directories and the legacy Pages deployment workflow. The stated project targets are Android API 24+ and iOS 14+; current iOS Podfile/Xcode deployment settings do not agree and iOS 14 support is NOT TESTED YET.
* **Dependency Updates:** Pinned Flutter SDK `>=3.47.5`, Dart SDK `^3.13.4`, Riverpod `3.5.0`, GoRouter `18.1.4`, Drift `2.35.4`, `sqlite3` `3.9.1` with `sqlite3mc` build hook, `flutter_secure_storage` `11.2.0`, and `cupertino_icons` `^2.0.0`.
* **Testing:** Expanded Flutter and C# test coverage. The test count and pass status for the current worktree are NOT VERIFIED YET; consult the CI run for a specific revision.

---

## [0.2.0+2] - 2026-11-01

### Milestone 1 & Milestone 2 Evaluation Release (`v0.2.1-m2`)

#### Security & Cryptography

* **Migrated from EOL SQLCipher:** Removed deprecated `sqlcipher_flutter_libs ^0.7.0+eol` and migrated to `sqlite3` (3.x) with SQLite3MultipleCiphers (`sqlite3mc`).
* **Fail-Closed Cipher Runtime:** Validates active cipher status via `PRAGMA cipher = 'sqlcipher';`. Throws typed `DatabaseEncryptionException` on failure; plaintext fallback is strictly prohibited.
* **Hardware-Backed Key Generation:** Automatically generates a 256-bit AES key via `Random.secure()` and stores it in `FlutterSecureStorage` (Android KeyStore / iOS Keychain).
* **Disk Header & Reopen Tests:** Added tests in `test/encryption_verification_test.dart` verifying that on-disk DB files do not contain the plaintext `"SQLite format 3\0"` header and that reopening with an incorrect key fails closed.
* **Android Backup Hardening:** Configured `android:allowBackup="false"` in `AndroidManifest.xml` to prevent ADB backup extraction.

#### Spaced Repetition (SRS) & Cognitive Accessibility

* **Pure-Dart 5-Box Leitner Engine:** Implemented `LeitnerScheduler` with intervals of 1, 3, 7, 14, and 30 days.
* **Profile-Driven Queue Defaults:** Uses a five-card default review limit for the ADHD profile and ten for other profiles. These are software defaults; their effect on students has not been evaluated.
* **Injected Clock Seam:** Abstracted `Clock` interface allows deterministic simulation of multi-day review schedules in unit tests.
* **Honest Attribution:** Set `groundingScore: null` for human-authored seed lessons and display "Seed lesson (author-written)" badge in provenance sheets.

#### Relational Database & Drift ORM

* **Foreign-Key Cascade Enforcement:** Foreign-key cascade constraints cleanly purge child flashcards and review progress records when parent lessons or notes are deleted.
* **Deterministic Deduplication:** Computes normalized SHA-256 `documentHash` on notes, preventing duplicate note insertion while returning canonical IDs.
* **Schema Migration Scaffold:** Migrated schema from version 1 to 2, introducing soft-delete (`is_deleted`) support for lessons.
* **Eliminated N+1 Queries:** Replaced sequential per-card progress lookups with batch SQL in-clause queries.

#### User Interface & Multi-Profile Design Systems

* **Profile Themes:** Added separate color and typography presets for ADHD, dyslexia, and autism, plus general display settings. Selected contrast pairs have automated checks; this is not a full WCAG conformance audit.
* **Responsive Text Scaling:** Added layout checks at 1.0x and 2.0x text scaling for selected screens; physical-device and screen-reader behavior remain NOT TESTED YET.
* **Flashcard Set Editor:** Added `/lesson/:id/edit` screen to edit set titles, update questions/answers, and add/remove cards.
* **Soft-Delete Trash & Recovery:** Implemented Recently Deleted bottom sheet with badge indicators, restoring lessons or permanently purging them.
* **Concept Map Graph:** Interactive node-edge visualization with pan/zoom (`InteractiveViewer`) and node provenance inspection.
