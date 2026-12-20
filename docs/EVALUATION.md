# Requirement and Milestone Traceability

This page links the current M1–M3 implementation to its code and automated checks. A test file shows that a behavior has a test; it does not by itself prove that behavior on every Android/iOS device or in real-world use.

## Milestone traceability

| Scope | Current implementation | Related checks | Limits |
| --- | --- | --- | --- |
| **M1: App foundations and contracts** | `lib/main.dart`, `lib/core/routing/app_router.dart`, profile/theme code, `docs/contracts/`, `assets/seed/` | `test/router_guard_test.dart`, `test/theme_wcag_test.dart`, `test/seed_contract_test.dart` | Accessibility impact on learners is NOT MEASURED YET. |
| **M2: Offline study and encrypted storage** | `lib/data/database/`, `lib/data/repositories/`, `lib/services/leitner_scheduler.dart`, lesson/map/review screens | `test/encryption_verification_test.dart`, `test/cascade_delete_test.dart`, `test/migration_test.dart`, `test/scheduler_test.dart`, `test/repository_test.dart`, `test/seed_importer_test.dart`, `test/widget_test.dart` | Physical-device key-storage behavior is NOT TESTED YET. |
| **M3: Capture, preprocessing, OCR, transcript review** | `lib/features/capture/capture_screen.dart`, `lib/services/image_preprocessor.dart`, `lib/services/ocr_service.dart`, `lib/features/ocr_review/ocr_review_screen.dart`, `lib/core/document_hash.dart` | `test/phase3_widget_test.dart`, `test/phase3_ocr_test.dart`, `test/ocr_benchmark_test.dart`, `test/document_hash_test.dart`, `test/m3_complete_pipeline_test.dart` | CER/WER helper math is tested; empirical handwriting accuracy and device performance are NOT MEASURED YET. Confirming a transcript does not create a lesson. |
| **M3: Proxy scaffold** | `server/NeuroScriptProxy/Program.cs`, `Services/RateLimiter.cs`, `Services/MockLessonGenerator.cs`, `lib/services/proxy_service.dart` | `test/phase3_proxy_test.dart`, `test/proxy_roundtrip_test.dart`, `server/NeuroScriptProxy.Tests/` | Configured builds can request a mock lesson from Saved scans. `docs/evidence/` has host and emulator logs. Deployed-server security is NOT TESTED YET. |
| **M4: Online lessons and tutor** | `server/NeuroScriptProxy/Services/GeminiLessonGenerator.cs`, `lib/features/lesson/study_assistant.dart`, `lib/services/proxy_service.dart` | `server/NeuroScriptProxy.Tests/GeminiTests.cs`, `test/study_assistant_test.dart`, `test/gemini_live_journey_test.dart` | Citation bounds are checked. Semantic grounding and model accuracy are NOT MEASURED YET; evidence logs are in `docs/evidence/`. |
| **M5: Accessible study** | `lib/features/common/read_aloud.dart`, `dictation.dart`, `lib/features/lesson/offline_options.dart`, `lib/services/pocket_tutor.dart` | `test/study_assistant_test.dart`, `test/december_m3_test.dart` | Physical speech, screen-reader behavior, offline inference and student benefit are NOT TESTED YET / NOT MEASURED YET. |

## Items not verified by automated tests

- Physical Android and iOS device behavior, including camera permissions, gallery behavior, OCR runtime, and secure-storage behavior: **NOT TESTED YET**.
- Real handwriting OCR accuracy, latency, memory use, or battery use: **NOT MEASURED YET**.
- Clinical or educational outcomes of the profiles, colors, spacing, or session cap: **NOT MEASURED YET**.
- Production deployment, network configuration, secret rotation, and multi-instance rate limiting: **NOT TESTED YET**.
- Physical-device speech, dictation, screen-reader behavior, and offline model inference: **NOT TESTED YET**.
- Dated run logs currently in `docs/evidence/` cover local host tests, release builds, and Android emulator gallery-image checks; they do not cover physical camera or iOS runs.

See [DEVICE_VERIFICATION_MATRIX.md](DEVICE_VERIFICATION_MATRIX.md) for platform setup status and [TESTING.md](TESTING.md) for test commands and file roles.
