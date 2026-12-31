# Contributing to NeuroScript AI

NeuroScript AI is a mobile learning assistant initially scoped for university students with dyslexia, ADHD, or autism. Additional disability groups are future scope. The repository contains the Flutter app, the approved Supabase backend (migrations and Edge Function `ai-chat`), assets and documentation. The earlier ASP.NET Core proxy is preserved in Git branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0` and is not part of `main`.

## Development workflow

1. Create a focused branch for the change (for example, `feat/lesson-review`, `fix/ocr-editor`, or `docs/profile-guidance`).
2. Keep the change within the project's mobile targets and current architecture unless the project scope is intentionally revised.
3. Update the relevant docs when behavior, dependencies, requirements, or evidence status changes.
4. Before proposing a change, run the applicable project checks below and report the command result for the revision you changed.

```sh
dart format lib test
flutter analyze --no-pub
flutter test --no-pub
deno check supabase/functions/ai-chat/index.ts   # optional locally; CI runs it
flutter build apk --debug
```

The CI workflow runs formatting, analysis, tests, a Deno type check of the Edge Function, an Android debug build, and documentation checks. CI results do not establish physical-device behavior or learning benefit. See [docs/TESTING_REPORT.md](docs/TESTING_REPORT.md).

## Documentation and evidence

- Describe implemented behavior separately from planned requirements.
- Treat profile names as selectable interface presets, not diagnoses or complete descriptions of students.
- Do not claim that a feature improves learning, reading comfort, focus, or sensory experience without relevant evaluation evidence.
- Do not invent benchmark scores, test results, device checks, study participants, or dates. Mark unmeasured results `NOT MEASURED YET` and untested behavior `NOT TESTED YET`.
- Store measured OCR/benchmark and device-verification evidence in `docs/evidence/` with dated logs before reporting results.
- Record candidate technologies for M4+ only in [docs/TECH_STACK.md](docs/TECH_STACK.md). Do not implement future features without updating the approved project scope.
- Keep the current database schema in `lib/data/database/tables.dart`. Treat [docs/schema.sql](docs/schema.sql) as planning-only SQL; it is not a migration or description of the current schema.
- The Podfile and Xcode project use iOS 15.5. iOS 14 remains an unmet target.

## Code structure

- Add screens and related widgets under `lib/features/<feature>/`.
- Put shared app models, routing, theme tokens, and reusable widgets in `lib/core/`.
- Keep persistence and repositories in `lib/data/`, and app services in `lib/services/`.
- Keep the approved cloud backend in `supabase/` (SQL migrations and `functions/ai-chat`). Do not add Azure or ASP.NET Core code to `main`.
- Preserve the project target of Android API 24+ and iOS 14+; non-mobile platforms are outside current scope.

For setup and package versions, see [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) and [docs/TECH_STACK.md](docs/TECH_STACK.md).
