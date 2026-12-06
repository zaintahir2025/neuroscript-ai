# Automated Testing Guide

The Flutter and ASP.NET Core test suites cover different parts of the project. Flutter tests run with `flutter test`; they use in-memory databases, mock HTTP clients, or fake OCR recognizers where needed. They do not replace physical-device checks.

## Run checks

```bash
flutter analyze
flutter test

dotnet build server/NeuroScriptProxy/NeuroScriptProxy.sln
dotnet test server/NeuroScriptProxy/NeuroScriptProxy.sln
```

Use the command output from the run being reported as evidence for a pass/fail result. Test totals are NOT VERIFIED YET for the current worktree.

## Flutter test files

| File | Main coverage |
| --- | --- |
| `test/widget_test.dart` | Main screen smoke and interaction checks. |
| `test/golden_test.dart` | Screen layout at standard and larger text scales. |
| `test/theme_wcag_test.dart` | Palette contrast calculations for supported profiles. |
| `test/scheduler_test.dart` | Leitner transitions, review queue, and metrics. |
| `test/repository_test.dart` | Drift-backed repository operations. |
| `test/encryption_verification_test.dart` | Secure key retrieval and encrypted-database fail-closed checks. |
| `test/cascade_delete_test.dart` | Foreign-key constraints and deletion cascades. |
| `test/migration_test.dart` | Schema version and migration behavior. |
| `test/document_hash_test.dart` | Text normalization and duplicate hash behavior. |
| `test/seed_contract_test.dart` | Seed JSON contract checks. |
| `test/seed_importer_test.dart` | Seed import behavior and repeat-import handling. |
| `test/ocr_benchmark_test.dart` | CER/WER calculation functions only; it does not measure actual handwriting recognition accuracy. |
| `test/phase3_ocr_test.dart` | Preprocessing and OCR orchestration with controlled recognizer results. |
| `test/phase3_widget_test.dart` | Capture/gallery and OCR review UI interactions. |
| `test/phase3_proxy_test.dart` | Dart proxy HTTP client requests and error responses using a test client. |
| `test/m3_complete_pipeline_test.dart` | M3 OCR review and local transcript storage behavior. |
| `test/router_guard_test.dart` | Route redirects before/after profile selection. |
| `test/journey_test.dart` | Combined onboarding and existing offline study journey. |
| `integration_test/app_journey_test.dart` | Device/emulator integration-test entry point. |

## ASP.NET Core tests

- `server/NeuroScriptProxy.Tests/RateLimiterTests.cs` checks the in-memory rolling-window limit.
- `server/NeuroScriptProxy.Tests/ProxyEndpointTests.cs` checks endpoint responses, authentication, and payload validation with an in-memory ASP.NET Core host.

## Not measured or not tested

- Physical-device camera/OCR speed and handwriting CER/WER: **NOT MEASURED YET**.
- Physical Android/iOS keychain or keystore behavior: **NOT TESTED YET**.
- Production proxy deployment, TLS configuration, secret rotation, and multi-instance rate limits: **NOT TESTED YET**.
- Clinical and educational outcomes: **NOT MEASURED YET**.
