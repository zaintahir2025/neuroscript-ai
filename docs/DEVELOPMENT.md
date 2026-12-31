# Development Setup

Date: 2026-12-31. Version 0.8.0. NeuroScript AI is a Flutter mobile app for Android and iOS with the approved Supabase cloud backend (Auth, Postgres, Storage, Edge Functions). There are no web, desktop or other platform projects. The earlier ASP.NET Core proxy is archived in branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0` and is not part of `main`.

## Required tools

- Flutter SDK `>=3.47.5` with Dart SDK `^3.13.4`
- Android SDK (actual app `minSdk` is 26; target SDK from Flutter is 36)
- Supabase CLI (optional for local app work; required to push migrations and deploy the Edge Function)
- Deno 2 (optional locally; CI type-checks the Edge Function)
- macOS, Xcode and CocoaPods for iOS builds; iOS setup uses iOS 15.5 and is NOT TESTED YET

## App commands

```sh
flutter pub get
dart format lib test
flutter analyze --no-pub
flutter test --no-pub
dart run build_runner build --delete-conflicting-outputs   # only after Drift schema changes
flutter build apk --release --no-pub                     # universal APK
```

To run from source for development only: `flutter run`. Normal users install the release APK and need no developer tools.

## Supabase commands

```sh
supabase login
supabase link --project-ref tzkcgkdfykhhwvenfemc
supabase db push                                            # applies migrations 0001-0003
supabase secrets set GEMINI_API_KEY=<key> GEMINI_MODEL=gemini-3.5-flash-lite AI_RATE_LIMIT=20
supabase functions deploy ai-chat
deno check supabase/functions/ai-chat/index.ts              # optional local type check
```

Migrations 0002/0003 and the Edge Function deployment are NOT DONE YET (CLI not logged in on the build host). Never commit Supabase secrets or put `GEMINI_API_KEY` in source files or the public APK.

## Public and online builds

The public build has no secret keys. Signed-in users use the Supabase Edge Function `ai-chat` with their session token and the publishable key. A personal Gemini key is optional for developer testing and stays in secure storage on the device. No proxy key is used.

## Repository layout

- `lib/core/`: config (`AppConfig`: Supabase URL/key, Edge Function URL, model validation), profile model, router, theme, shared widgets
- `lib/data/`: Drift encrypted database and chat/profile/study repositories
- `lib/features/`: home, chat, library, profile, auth, onboarding, splash, settings, read-aloud/dictation helpers, providers
- `lib/services/`: AI routing, on-device Qwen/download, offline coach, OCR, PDF text extraction, Supabase auth, sync, study material parser
- `supabase/migrations/`: SQL migrations 0001–0003
- `supabase/functions/ai-chat/`: approved Edge Function (Deno TypeScript)
- `android/`, `ios/`: native wrappers
- `assets/`: app icon/logo, Atkinson font and license
- `test/`: Flutter unit/widget tests
- `docs/`: architecture, API, privacy, testing, evidence, requirements, ADRs

## Conventions

- Keep the app honest: no diagnosis claims, no fabricated measurements, mark unverified items NOT TESTED YET / NOT MEASURED YET.
- Do not add a new stack, web platform or external database. Cloud stays on Supabase.
- Keep encryption fail-closed and model downloads size/hash checked.
- Put new evidence under `docs/evidence/` with a date in the filename.
