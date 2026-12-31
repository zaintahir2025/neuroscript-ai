# Evaluation and Evidence Boundaries

Date: 2026-12-31. Version 0.8.0. Approved cloud backend: Supabase Edge Functions (ADR-007).

## Verified in this run (automated)

- `dart format lib test`: 0 changed.
- `flutter analyze --no-pub`: No issues found.
- `flutter test --no-pub`: **54 tests passed, 0 failed**.
- Deno type check of `supabase/functions/ai-chat/index.ts`: NOT RUN locally (Deno not installed); CI step passed in run `52992845425`.
- Release APK built and verified: see `docs/evidence/20261231-final-review-0.8.0.txt` and the final report.
- Historical only (archived branch `archive/aspnet-core`, tag `archive-aspnet-core-0.7.0`): `dotnet test` 94 total, 93 passed, 1 skipped (live Gemini), 0 failed. Not part of the 0.8.0 `main` tree.

## Traceability (requirement → implementation → evidence)

| Requirement area | Implementation | Evidence |
|---|---|---|
| Chat and fallback | `ai_chat_service.dart`, `ai_orchestration.dart`, `offline_study_coach.dart` | `test/ai_chat_service_test.dart` (15), `test/offline_study_coach_test.dart` (7) |
| Supabase Edge Function AI backend (FR-09, FR-23) | `supabase/functions/ai-chat/index.ts`, `supabase/config.jsonc`, `supabase/migrations/0003_ai_rate_limit_and_grants.sql`, `lib/core/app_config.dart`, `lib/features/providers.dart` | `test/ai_chat_service_test.dart` (request headers/body, source label, error fallback with fake client); CI Deno type check; deployed function and live call NOT TESTED YET |
| Preserved history (FR-24) | Branch `archive/aspnet-core`, tag `archive-aspnet-core-0.7.0` at `e425560`; proposal PDF and midterm plan unchanged | `git branch`, `git tag`, this run's evidence log |
| Encrypted local storage | `connection_native.dart`, `database.dart` | Existing repository tests; physical keystore NOT TESTED YET |
| Notes and library | `study_repository.dart`, `library_screen.dart`, `note_editor_screen.dart` | `test/study_repository_test.dart` (4) |
| Interactive flashcards/quiz/mind map | `study_material_parser.dart`, `study_players.dart`, `study_set_screen.dart` | `test/study_material_parser_test.dart` (5), `test/study_players_test.dart` (3) |
| Navigation and large text | `study_nav.dart`, `app_router.dart` | `test/app_shell_test.dart` (1), `test/router_guard_test.dart` (4) |
| Auth validation and errors | `auth_service.dart`, `login_screen.dart` | `test/auth_service_test.dart` (4); live auth NOT TESTED YET |
| Profile, sync, account deletion | `profile_screen.dart`, `edit_profile_screen.dart`, `sync_service.dart`, migrations 0002/0003 | Code review and unit tests only; hosted migration and live tests NOT DONE |
| OCR/PDF import | `image_text_ocr.dart`, `pdf_extractor.dart` | Code present; accuracy NOT MEASURED YET |
| TTS/STT | `read_aloud.dart`, `dictation.dart` | Code present; device NOT TESTED YET |

## Requirement → evidence summary

| Requirement | Status |
|---|---|
| FR-03 source labels | Covered by widgets/tests; labels now include `Supabase Edge Function` |
| FR-09, FR-23 Edge Function backend | Source and migration present; local fake-client tests pass; hosted deploy NOT DONE |
| FR-24 history preservation | Archive branch/tag and unchanged proposal/midterm files verified |
| NFR-04 security | Code/migrations/function implemented; live RLS and JWT tests NOT DONE |
| NFR-06 quality | Format/analyze/54 tests pass; APK evidence recorded separately |

## NOT TESTED YET / NOT MEASURED YET

- Physical-phone/emulator install and ALL runtime UI flows for 0.8.0.
- Hosted Supabase migrations 0002/0003, Edge Function deployment, live auth, RLS, sync, account deletion, Edge AI and rate limiting.
- Deno local type check; live Gemini through the Edge Function.
- Qwen download/inference on a device; OCR accuracy; TTS/STT.
- iOS build; performance benchmarks; Dart coverage percentage; full accessibility/WCAG audit; student usability and learning outcomes.
- Production signing keystore.

## Approvals

- Supervisor approval of the ASP.NET Core → Supabase Edge Functions migration: **approved** (reported by the project team on 2026-12-31; recorded in ADR-007). No written approval artifact is stored in the repository; keep the written record with the FYP documents.

Do not cite earlier milestone numbers as 0.8.0 results unless the matching dated evidence file is read.
