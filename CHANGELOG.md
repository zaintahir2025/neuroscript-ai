# Changelog

All notable changes to the **NeuroScript AI** project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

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
