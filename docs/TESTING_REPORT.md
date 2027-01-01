# Testing Report

## 0.8.1 — 2026-01-01

| Check | Command | Result |
|---|---|---|
| Format | `dart format --output=none --set-exit-if-changed lib test` | 61 files, 0 changed |
| Static analysis | `flutter analyze` | **No issues found** |
| Flutter tests | `flutter test` | **66 passed, 0 failed** |
| Edge Function type check | `deno check supabase/functions/ai-chat/index.ts` | NOT RUN locally (Deno not installed); CI runs it |
| Release APK | `flutter build apk --release` | Universal APK built; size and SHA-256 in `docs/evidence/20270101-release-notes-v0.8.1.md` |

New in 0.8.1: `test/sync_service_test.dart` (8 tests: pushed/pulled counters, opt-in chat sync, incremental second sync, remote rows and tombstones, transient retry, failed-step accounting, single-flight, wrong-session rejection; plus privacy setting defaults) and `test/cloud_policy_test.dart` (2 tests: release build keeps cloud AI off). Repository tests now cover updatedAt on tombstone and rename.

Hosted Supabase live checks (2027-01-01, temporary account, synthetic data, account deleted after): no-auth POST 401 `UNAUTHORIZED`, OPTIONS 204, one signed-in chat message 200, 21st request in the window 429 `RATE_LIMITED`, `delete_my_account` 204 and old token then 403. Cross-account RLS, cross-device sync from the app, Qwen, OCR, TTS/STT and accessibility on a device are NOT TESTED YET.

## 0.8.0 — 2026-12-31

Date: 2026-12-31. Environment: Windows host, Flutter 3.47.5 / Dart 3.13.4, Android build-tools 36.0.0. Raw details are recorded in `docs/evidence/`.

## Commands and results

| Check | Command | Result |
|---|---|---|
| Code generation | `dart run build_runner build` | Built; schema version 4 generated |
| Format | `dart format lib test` | 59 files, 0 changed |
| Static analysis | `flutter --no-version-check analyze --no-pub` | **No issues found** |
| Flutter tests | `flutter --no-version-check test --no-pub` | **54 passed, 0 failed** |
| Edge Function type check | `deno check supabase/functions/ai-chat/index.ts` | NOT RUN locally (Deno not installed); CI step passed in run `52992845425` |
| Release APK | `flutter build apk --release --no-pub` | Result and checksum in final evidence log |

Historical only (archived branch `archive/aspnet-core`, tag `archive-aspnet-core-0.7.0`, commit `e425560`): `dotnet build` 0 warnings/0 errors; `dotnet test` 94 total, 93 passed, 1 skipped (live Gemini), 0 failed. These are not part of the 0.8.0 `main` tree.

## Flutter test inventory (54 tests)

- `test/ai_chat_service_test.dart` (15): Edge Function request headers/body and source label, Edge error fallback, direct Gemini path, local/coach fallback ordering, language handling, safety blocks, offline-only, mocked HTTP clients.
- `test/chat_repository_test.dart` (6): session/message persistence, title, attachments, soft delete, ordering.
- `test/offline_study_coach_test.dart` (7): rule-based breakdown answers in English, Roman Urdu and Urdu.
- `test/router_guard_test.dart` (4): splash/onboarding routing to Home.
- `test/inclusive_preferences_test.dart` (5): profile preset, themes, preference JSON round-trip, widget spacing.
- `test/study_material_parser_test.dart` (5): parsing flashcards/quiz/mind map, multilingual labels, empty reply, flatten outline, answer overlap.
- `test/study_repository_test.dart` (4): notes CRUD and soft delete, study set payloads, per-owner isolation, profile separation.
- `test/auth_service_test.dart` (4): email/password/name validation and friendly error mapping.
- `test/study_players_test.dart` (3): flashcard reveal gating, quiz attempt gating and score callback, mind map outline.
- `test/app_shell_test.dart` (1): four navigation destinations visible at 200% text scale.

## NOT TESTED YET / NOT MEASURED YET

- Physical Android device or emulator for 0.8.0: APK install/launch, auth flow, sync, account deletion, camera OCR, TTS/STT, reading ruler/focus mode, large-text visual review.
- Hosted Supabase: applying migrations 0002/0003, deploying `ai-chat`, live sign up/sign in/session restore/password reset/email change, RLS and cross-account tests, cross-device sync, actual account deletion, live Edge AI request, rate-limit check and safety check.
- Deno local type check; live Gemini through the Edge Function.
- Dart coverage percentage and performance benchmarks for 0.8.0.
- iOS build and device run (Windows host).
- Full accessibility/WCAG audit, student usability and learning outcomes.
