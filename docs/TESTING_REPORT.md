# Testing Report — 0.6.0 Final Release

Date: 2026-12-31. Environment: Windows host, .NET SDK 10.0.405, project Flutter/Dart SDK, Android build-tools 36.0.0. Full raw details are in `docs/evidence/20261231-final-release.txt`.

## Commands and results

| Check | Command | Result |
|---|---|---|
| Dependencies | `flutter pub get` | Changed 1 dependency (removed unused `mocktail`) |
| Format | `dart format .` | Formatted 38 files (1 changed) |
| Static analysis | `flutter analyze` | **No issues found** |
| Flutter tests | `flutter test --coverage` | **34 passed, 0 failed** |
| Dart line coverage | `coverage/lcov.info` | 896 / 4,194 lines (21.4%) |
| Backend restore/build | `dotnet restore` / `dotnet build ... --configuration Release` | **0 warnings, 0 errors** |
| Backend tests | `dotnet test ... --configuration Release` with coverage | **89 passed, 1 skipped, 0 failed** (90 total) |
| Skipped backend test | `GeminiTests.LiveSyntheticLesson` | Live Gemini test skipped; no quota used |
| Backend coverage | Cobertura XML | Line **87.67%**, branch **71.08%** |
| Dependency vulnerabilities | `dotnet list ... package --vulnerable --include-transitive` | No vulnerable packages reported |
| Release APK | `flutter clean && flutter pub get && flutter build apk --release` | Built universal APK, 64,088,892 bytes |
| APK integrity/signing | `apksigner verify --print-certs`, `aapt2 dump badging` | Verifies (v2 scheme); `ai.neuroscript.app`, 0.6.0+6000, minSdk 26, target 36, ABIs arm64-v8a/armeabi-v7a/x86_64 |
| Emulator fresh install | `adb install -r apk/NeuroScript.apk` (emulator-5554, network disabled) | Success; onboarding displayed |
| Offline chat | Emulator UI: General profile → New chat → "Explain cell parts" | Reply labelled "On-device coach" shown offline |
| In-place update | Installed tracked 0.4.2 APK, then `adb install -r` 0.6.0 | Success; version 6000 launched, no FATAL EXCEPTION |

## Flutter test inventory (34 tests)

- `test/ai_chat_service_test.dart`: fallback ordering, language handling, proxy/Gemini parsing, mocked clients.
- `test/chat_repository_test.dart`: session/message persistence and ordering.
- `test/offline_study_coach_test.dart`: rule-based breakdown/answer behavior.
- `test/router_guard_test.dart`: splash/onboarding routing.
- `test/inclusive_preferences_test.dart`: general profile, themes, preference JSON round-trip/clamp/defaults, line/letter spacing widget rendering.

## Backend test inventory (90 total)

Includes `ProxyEndpointTests`, `BackendHardeningTests`, `ChatServiceTests`, `ProxyGuardTests`, `RateLimiterConcurrencyTests`, `GeminiTests`, `RateLimiterTests`, and new `SourceSupportTests` (conservative lexical source-support check). Failure simulations cover 429/503/500/400, malformed/empty responses, safety block, timeout, auth, rate limits, oversized bodies, retries and cancellation.

## Screenshots from the running emulator build

- `docs/images/01-onboarding.png`
- `docs/images/02-offline-chat.png`
- `docs/images/03-settings.png`

The emulator showed an Android system "Process system isn't responding" dialog once on first slow launch; it was dismissed with Wait and the app rendered correctly. This was a system dialog on the slow emulator, not an app crash.

## NOT TESTED YET / NOT MEASURED YET

- Physical Android phone: normal package-installer flow, in-app 397 MB Qwen download, model integrity failure path, Qwen inference speed/reply quality, low-memory gate, camera/photo OCR accuracy, TTS/STT, keystore backing, reading ruler/focus mode visual review, airplane-mode use.
- iOS build and device run (Windows host).
- Live Gemini API, deployed ASP.NET Core proxy, TLS/HSTS, multi-instance rate limits, GitHub Actions run (checked after push if available).
- Full accessibility/WCAG audit, student usability and learning outcomes.
