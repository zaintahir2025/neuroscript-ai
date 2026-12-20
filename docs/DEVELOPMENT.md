# Development Setup

This guide covers the current Android/iOS Flutter app and the separately runnable ASP.NET Core proxy. The app's intended purpose is a learning assistant for students with dyslexia, ADHD, or autism; the current code implements three presentation presets. Additional disability groups are future scope.

## Required tools

- Flutter SDK `>=3.47.5` with Dart SDK `^3.13.4`
- Android SDK for Android API 24 or later
- macOS, Xcode, and CocoaPods for iOS builds
- .NET 10 SDK only when building or running the proxy

The Podfile and Xcode project use iOS 15.5. The proposed iOS 14 target is unsupported by this configuration. iOS builds are NOT TESTED YET.

## Set up and run the mobile app

```sh
flutter pub get
flutter run
```

Generated Drift code is committed. Rebuild it after changing database declarations:

```sh
dart run build_runner build --delete-conflicting-outputs
```

## Run the proxy separately

```sh
dotnet run --project server/NeuroScriptProxy --launch-profile http
```

The proxy is a separate M3 scaffold with a deterministic mock provider. It requires `NEUROSCRIPT_PROXY_API_KEY` to accept generation requests in the configured environment, and can be used by the saved scan reader after consent. See [API.md](API.md) and [PRIVACY_AND_SECURITY.md](PRIVACY_AND_SECURITY.md).

## Project checks

```sh
dart format .
flutter analyze
flutter test
dotnet build server/NeuroScriptProxy/NeuroScriptProxy.sln
dotnet test server/NeuroScriptProxy/NeuroScriptProxy.sln
flutter build apk --debug
```

These are project commands, not a report that they were run for a particular revision. Use actual command output and CI results when reporting verification. See [TESTING.md](TESTING.md).

## Repository layout

- `lib/app/`, `lib/core/`: app setup, shared models, routing, themes, and widgets.
- `lib/data/`: Drift database, models, and repositories.
- `lib/features/`: task-focused screens and widgets.
- `lib/services/`: OCR, preprocessing, seed import, review scheduling, and proxy client.
- `assets/seed/`: bundled study units.
- `docs/`: requirements, architecture, evidence limits, and project guides.
- `server/NeuroScriptProxy/`: independent ASP.NET Core API scaffold.
- `test/`, `integration_test/`: Dart unit/widget tests and integration-test entry point.
- `android/`, `ios/`: native app wrappers and platform configuration.

## Implementation conventions

- Keep M1–M3 behavior distinct from planned work. Store M4+ candidate technologies in [TECH_STACK.md](TECH_STACK.md).
- Do not describe profile settings as treatments or claim learning/accessibility benefits without evaluation evidence.
- Keep database declarations in `lib/data/database/tables.dart`; update the Drift-generated file through `build_runner` when needed.
- Keep app screens organized by feature under `lib/features/` and use existing providers and repositories for state/data access.
- Update the relevant requirements, architecture, and verification documents when behavior changes.

## Continuous integration

The GitHub Actions workflow at `.github/workflows/ci.yml` runs formatting checks, Flutter analysis and tests, backend tests, an Android debug build, Markdown lint, and Markdown link checks. A workflow result applies to the commit and environment shown in GitHub Actions; it should not be generalized to untested devices or user outcomes.
