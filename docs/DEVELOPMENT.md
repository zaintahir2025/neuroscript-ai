# Development Setup

Date: 2026-12-31. NeuroScript AI is a Flutter mobile app for Android and iOS with an optional ASP.NET Core .NET 10 proxy. There are no web, desktop or other platform projects.

## Required tools

- Flutter SDK `>=3.47.5` with Dart SDK `^3.13.4`
- Android SDK (actual app `minSdk` is 26; target SDK from Flutter is 36)
- .NET 10 SDK only for the backend proxy and its tests
- macOS, Xcode and CocoaPods for iOS builds; iOS setup uses iOS 15.5 and is NOT TESTED YET

## App commands

```sh
flutter pub get
dart format .
flutter analyze
flutter test --coverage
dart run build_runner build --delete-conflicting-outputs   # only after Drift schema changes
flutter build apk --release                                # universal APK
```

To run from source for development only: `flutter run`. Normal users install the release APK and need no developer tools.

## Backend commands

```sh
dotnet restore server/NeuroScriptProxy/NeuroScriptProxy.sln
dotnet build server/NeuroScriptProxy/NeuroScriptProxy.sln --configuration Release
dotnet test server/NeuroScriptProxy/NeuroScriptProxy.sln --configuration Release
dotnet list server/NeuroScriptProxy/NeuroScriptProxy.sln package --vulnerable --include-transitive
```

Run locally with the mock provider:

```sh
NEUROSCRIPT_PROXY_API_KEY=local-dev-key LESSON_PROVIDER=mock \
  dotnet run --project server/NeuroScriptProxy --urls http://127.0.0.1:5255
```

For Gemini mode, set `LESSON_PROVIDER=gemini`, `GEMINI_API_KEY`, `GEMINI_MODEL` and `NEUROSCRIPT_PROXY_API_KEY` in the server environment. Never put keys in source files or build the public APK with a Gemini key or reusable proxy key.

## Public and online builds

The default build has no API keys and uses on-device paths only. A configured proxy or direct Gemini build must use a trusted HTTPS origin and secrets supplied at build time from the environment. Such builds are private and must not be published. The direct Gemini option embeds a key in the client and is for private testing only.

## Repository layout

- `lib/core/`: config, profile model, router, theme, shared widgets
- `lib/data/`: Drift encrypted database and chat/profile repositories
- `lib/features/`: onboarding, splash, chat, settings, read-aloud/dictation helpers, providers
- `lib/services/`: AI routing, on-device Qwen/download, offline coach, OCR, PDF text extraction, install ID
- `android/`, `ios/`: native wrappers
- `assets/`: app icon/logo, Atkinson font and license
- `server/NeuroScriptProxy/`: ASP.NET Core API; `server/NeuroScriptProxy.Tests/`: xUnit tests
- `test/`: Flutter unit/widget tests
- `docs/`: architecture, API, privacy, testing, evidence, requirements
- `tool/`: only active deployment helper scripts (`run-online.ps1`, `smoke-azure.ps1`)

## Conventions

- Keep the app honest: no diagnosis claims, no fabricated measurements, mark unverified items NOT TESTED YET / NOT MEASURED YET.
- Do not add a new stack, web platform or external database.
- Keep encryption fail-closed and model downloads size/hash checked.
- Put new evidence under `docs/evidence/` with a date in the filename.
