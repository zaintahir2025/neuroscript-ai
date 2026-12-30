# Device Verification Matrix

Date: 2026-12-31, version 0.6.0. No physical Android or iOS device was available in this environment. Emulator checks do not replace phone testing.

| Area | Windows host | Android emulator | Physical Android | iOS |
|---|---|---|---|---|
| Build release APK | Passed (see final evidence) | N/A | N/A | NOT TESTED (Windows host) |
| Fresh install / launch | N/A | Checked in final evidence | NOT TESTED YET | NOT TESTED |
| In-place update from 0.5.0 debug-signed APK | N/A | Checked if prior package present; see evidence | NOT TESTED YET | NOT TESTED |
| Onboarding and profile selection | Widget tests pass | Emulator UI check in evidence | NOT TESTED YET | NOT TESTED |
| Reading ruler, focus mode, spacing | Widget/model tests pass | NOT TESTED YET | NOT TESTED YET | NOT TESTED YET |
| In-app Qwen 397 MB download | Unit/hash logic only | NOT TESTED in final run | NOT TESTED YET | NOT TESTED |
| Qwen offline inference | — | NOT TESTED in final run | NOT TESTED YET | NOT TESTED |
| Rule-based offline coach | Unit tests pass | Offline launch check in evidence | NOT TESTED YET | NOT TESTED |
| Camera/photo OCR and PDF | Build only | NOT TESTED YET | NOT TESTED YET | NOT TESTED YET |
| TTS and speech-to-text | Build only | NOT TESTED YET | NOT TESTED YET | NOT TESTED YET |
| Encrypted DB and keystore | Unit tests only | NOT TESTED YET | NOT TESTED YET | NOT TESTED YET |
| Backend proxy (mock) | Tests pass | N/A | N/A | N/A |
| Live Gemini / deployed proxy | NOT TESTED | N/A | N/A | N/A |

All earlier device evidence in `docs/evidence/` is historical and applies to older builds/models. Re-test on a real device before making phone-behavior claims.
