# NeuroScript AI: Technical Stack & Dependency Manifest

NeuroScript AI is a mobile learning assistant initially scoped for university students with dyslexia, ADHD, or autism. Additional disability groups are future scope. This is the source of truth for versions configured in `pubspec.yaml`, native project files, and server project files, plus technologies under consideration for future milestones. Version entries reflect this repository; they are not a claim that every package is the latest available release.

---

## 1. Master Tech Stack Matrix

| Proposal Item | Package / Tool | Chosen Version | Status | Notes |
| :--- | :--- | :--- | :--- | :--- |
| **Mobile Application Framework** | Flutter SDK / Dart SDK | Flutter >=3.47.5 / Dart ^3.13.4 | Implemented (M1) | Android API 24+. The iOS build minimum is 15.5. |
| **State Management** | `flutter_riverpod` | `3.5.0` | Implemented (M1-M3) | Providers supply app state and dependencies. |
| **Application Routing** | `go_router` | `18.1.4` | Implemented (M1-M3) | Declarative routes and onboarding redirects. |
| **Relational Database ORM** | `drift` / `drift_dev` | `2.35.4` / `2.35.3` | Implemented (M2) | Reactive compile-time type-safe SQLite ORM with atomic transactions and foreign key cascades. |
| **Database Encryption Engine** | `sqlite3` + `sqlite3mc` build hook | `3.9.1` | Implemented (M2) | SQLite3MultipleCiphers in SQLCipher-compatible mode (`PRAGMA cipher = 'sqlcipher'`) with fail-closed configuration checks. See [ADR-004](adr/ADR-004-sqlite3mc-encryption-migration.md). |
| **Platform Key Storage** | `flutter_secure_storage` | `11.2.0` | Implemented (M2) | Stores the 256-bit database key through platform secure-storage APIs; physical hardware backing is NOT TESTED YET. |
| **Cryptographic Hashing** | `crypto` | `^3.0.8` | Implemented (M3) | SHA-256 hashing of normalized confirmed transcripts for duplicate detection. |
| **OCR Text Recognition** | `google_mlkit_text_recognition` | `1.0.3` | Implemented (M3) | On-device Google ML Kit Latin script recognizer. Sole OCR engine; all web/Tesseract.js remnants removed. |
| **Image Preprocessing** | `image` (pure Dart) | `4.13.1` | Implemented (M3) | Resizing, grayscale, contrast adjustment, smoothing, tilt estimation, and optional binarization in a background isolate. Binarization is off by default. Runtime performance is NOT MEASURED YET. |
| **Camera Viewfinder** | `camera` | `^0.12.2` | Implemented (M3) | Camera capture support; physical-device behavior is NOT TESTED YET. |
| **Media Library Picker** | `image_picker` | `^1.2.4` | Implemented (M3) | Gallery image selection for handwritten note import. |
| **HTTP Client (App)** | `http` | `^1.6.0` | Implemented as M3 scaffold | REST client for ASP.NET Core proxy endpoints; available from Saved scans after consent in configured builds. |
| **Backend Web Framework** | ASP.NET Core (.NET 10 LTS) | `.NET 10.0` | Implemented as separate M3 scaffold | Rate-limited API with mock and Gemini providers. Optional in configured builds. Production hosting and security are NOT TESTED YET. |
| **Backend Testing Suite** | `xUnit` + `Microsoft.AspNetCore.Mvc.Testing` | `2.9.3` / `10.0.0` | Implemented (M3) | Integration and unit testing for proxy endpoints, sliding-window rate limiter, and authentication guards. |
| **Cloud lessons and tutoring** | Gemini via ASP.NET Core | Configurable GEMINI_MODEL | Integrated | Lesson creation, follow-ups, hints and answer checks through the proxy. Accuracy is NOT MEASURED YET. |
| **Offline passage selection** | `llamadart` | 0.13.2 | Optional Android setup | Qwen2.5 0.5B Instruct Q4_K_M. Supports evidence selection. Physical-device inference is NOT TESTED YET. |
| **On-Device Embedding & Semantic Grounding** | `all-MiniLM-L6-v2` via ONNX Runtime / TFLite (candidates) | *Planned* | Under consideration for M4+ | Candidate approach only; source-grounding accuracy and suitability are NOT MEASURED YET. |
| **Read aloud** | `flutter_tts` | 4.2.5 | Integrated | Device speech with progress highlighting where available. |
| **Voice typing** | `speech_to_text` | 7.5.0 | Integrated | User-initiated editable dictation. Device service may use network. |
| **Design Language & Icons** | Material Design 3 and `cupertino_icons` | Flutter SDK and `^2.0.0` | Implemented (M1-M3) | Profile-based colors and typography plus general display controls. Selected contrast pairs have automated checks; full WCAG conformance is NOT TESTED YET. |

---

## 2. Platform Targets

* **Project targets:** Android API 24+ and iOS 14+.
The Podfile and Xcode project use iOS 15.5. The proposed iOS 14 target is unsupported by this configuration. iOS builds are NOT TESTED YET.
* **Other platforms:** Web, Windows, macOS, and Linux are outside the project scope.
