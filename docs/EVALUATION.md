# Requirement and Milestone Traceability

This page links the current M1–M3 implementation to its code and automated checks. A test file shows that a behavior has a test; it does not by itself prove that behavior on every Android/iOS device or in real-world use.

## Milestone traceability

| Scope | Current implementation | Related checks | Limits |
| --- | --- | --- | --- |
| **M1: App foundations and contracts** | `lib/main.dart`, `lib/core/routing/app_router.dart`, profile/theme code, `docs/contracts/`, `assets/seed/` | `test/router_guard_test.dart`, `test/theme_wcag_test.dart`, `test/seed_contract_test.dart` | Accessibility impact on learners is NOT MEASURED YET. |
| **M2: Offline study and encrypted storage** | `lib/data/database/`, `lib/data/repositories/`, `lib/services/leitner_scheduler.dart`, lesson/map/review screens | `test/encryption_verification_test.dart`, `test/cascade_delete_test.dart`, `test/migration_test.dart`, `test/scheduler_test.dart`, `test/repository_test.dart`, `test/seed_importer_test.dart`, `test/widget_test.dart` | Physical-device key-storage behavior is NOT TESTED YET. |
| **M3: Capture, preprocessing, OCR, transcript review** | `lib/features/capture/capture_screen.dart`, `lib/services/image_preprocessor.dart`, `lib/services/ocr_service.dart`, `lib/features/ocr_review/ocr_review_screen.dart`, `lib/core/document_hash.dart` | `test/phase3_widget_test.dart`, `test/phase3_ocr_test.dart`, `test/ocr_benchmark_test.dart`, `test/document_hash_test.dart`, `test/m3_complete_pipeline_test.dart` | CER/WER helper math is tested; empirical handwriting accuracy and device performance are NOT MEASURED YET. Confirming a transcript does not create a lesson. |
| **M3: Proxy scaffold** | `server/NeuroScriptProxy/Program.cs`, `Services/RateLimiter.cs`, `Services/MockLessonGenerator.cs`, `lib/services/proxy_service.dart` | `test/phase3_proxy_test.dart`, `server/NeuroScriptProxy.Tests/` | The mock endpoint is separate from the mobile scan/review flow and does not call an AI provider. Deployed-server security is NOT TESTED YET. |

## Items not verified by automated tests

- Physical Android and iOS device behavior, including camera permissions, gallery behavior, OCR runtime, and secure-storage behavior: **NOT TESTED YET**.
- Real handwriting OCR accuracy, latency, memory use, or battery use: **NOT MEASURED YET**.
- Clinical or educational outcomes of the profiles, colors, spacing, or session cap: **NOT MEASURED YET**.
- Production deployment, network configuration, secret rotation, and multi-instance rate limiting: **NOT TESTED YET**.

See [DEVICE_VERIFICATION_MATRIX.md](DEVICE_VERIFICATION_MATRIX.md) for platform setup status and [TESTING.md](TESTING.md) for test commands and file roles.
