# NeuroScript AI

[![CI](https://github.com/zaintahir2025/neuroscript-ai/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/zaintahir2025/neuroscript-ai/actions/workflows/ci.yml)
[![Flutter](https://img.shields.io/badge/Flutter-%3E%3D3.47.5-blue.svg)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-%5E3.13.4-blue.svg)](https://dart.dev)
[![.NET](https://img.shields.io/badge/.NET-10.0%20LTS-purple.svg)](https://dotnet.microsoft.com)
[![Tests](https://img.shields.io/badge/Automated-Test%20Suites-brightgreen.svg)](docs/TESTING.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

NeuroScript AI is an offline-first study app for university learners who want adjustable reading and study layouts. The current M1–M3 build has ADHD, Dyslexia, and Autism presentation profiles; encrypted local storage; three bundled study units with flashcards and concept maps; Leitner review scheduling; and camera/gallery capture with on-device OCR and transcript editing. Confirmed scans are saved locally as transcripts.

---

## What Works Today vs What is Planned

| Capability | Milestone | Status | Technical Details |
| :--- | :--- | :--- | :--- |
| **Note Ingestion & Camera** | M1–M3 | **Implemented** | Camera viewfinder with framing guide, gallery image import (1–5 pages). |
| **Image Preprocessing** | M1–M3 | **Implemented** | Pure-Dart `image` package in background isolate (grayscale, contrast, smoothing, deskew). |
| **On-Device OCR & Review** | M1–M3 | **Implemented** | Google ML Kit Text Recognition with 1-based line numbering (`L1`, `L2`, ...) & full editor. |
| **Encrypted Database** | M1–M3 | **Implemented** | Drift ORM on SQLite with `sqlite3mc` (SQLCipher AES-256 mode), key in `FlutterSecureStorage`. |
| **Spaced Repetition & Maps** | M1–M3 | **Implemented** | Deterministic 5-box Leitner scheduler, interactive canvas concept map with pinch-to-zoom. |
| **M3 Proxy Scaffold** | M3 | **Implemented separately** | ASP.NET Core rate-limiting gateway with deterministic mock response; it is not called by the capture/review UI. |

---

## App Interface Preview

| ADHD Profile (Focus) | Dyslexia Profile (Soft Cream) | Autism Profile (Calm Teal) |
| :---: | :---: | :---: |
| ![ADHD Profile Library](docs/images/library_adhd.png) | ![Dyslexia Profile Library](docs/images/library_dyslexia.png) | ![Autism Profile Library](docs/images/library_autism.png) |
| *5-card micro-sessions, minimal clutter* | *Anti-glare background, high readability* | *Predictable structure, low sensory noise* |

| Concept Map Navigation | Flashcard Active Recall | Accessibility Settings |
| :---: | :---: | :---: |
| ![Concept Map View](docs/images/concept_map.png) | ![Flashcard Review](docs/images/flashcard_review.png) | ![Settings Screen](docs/images/settings.png) |
| *Visual relationship graph with zoom* | *Dual study paths with source line citations* | *Profile selection, scale & motion toggles* |

---

## How It Works

```mermaid
flowchart LR
    A["Bundled seed JSON units"] --> B["Encrypted SQLite\n(AES-256 sqlite3mc)"]
    B --> C["Flashcards & Concept Maps"]
    C --> D["Leitner Review"]
    E["Camera / Gallery"] --> F["Image preprocessing\n(Dart isolate)"]
    F --> G["On-device OCR\n(Google ML Kit)"]
    G --> H["Editable numbered transcript"]
    H --> I["Confirm & hash transcript"]
    I --> B
```

---

## Tech Stack Summary

| Layer | Component | Version | Role & Notes |
| :--- | :--- | :--- | :--- |
| **Mobile App** | Flutter SDK | `>=3.47.5` | Mobile client (Android API 24+, iOS Podfile target 15.5). |
| **Language** | Dart SDK | `^3.13.4` | Sound null-safe client application logic. |
| **State & Router** | Riverpod / GoRouter | `3.5.0` / `18.1.4` | Reactive unidirectional data flow and declarative routing. |
| **Database** | Drift / sqlite3mc | `2.35.4` / `3.9.1` | Encrypted local persistence (`PRAGMA cipher = 'sqlcipher'`). |
| **Platform Secure Storage** | flutter_secure_storage | `11.2.0` | Stores the 256-bit database key through the platform secure-storage API; physical hardware backing is NOT TESTED YET. |
| **OCR Engine** | ML Kit Text Recognition | `1.0.3` | Sole optical character recognition engine (on-device CNN). |
| **Image Pipeline** | Pure-Dart `image` | `4.13.1` | Bounded resize, grayscale, dynamic contrast, spatial smoothing, deskew. |
| **Backend Gateway** | ASP.NET Core | `.NET 10 LTS` | Rate-limiting proxy gateway (`server/NeuroScriptProxy/`). |
| **Lesson Response** | ASP.NET Core proxy | .NET 10 LTS | M3 proxy demo uses deterministic mock responses; it is not called by the current mobile flow. |

*For a full explanation and file-by-file index, see [docs/PROJECT_GUIDE.md](docs/PROJECT_GUIDE.md). For package details and planned packages, see [docs/TECH_STACK.md](docs/TECH_STACK.md).*

---

## Getting Started

### Prerequisites

* Flutter SDK `>=3.47.5` and Dart SDK `^3.13.4`
* Android SDK (API 24+) or iOS toolchain (Xcode 15+)
* .NET 10.0 SDK (for running the backend proxy)

### 1. Run the Mobile App

```bash
# Clone the repository
git clone https://github.com/zaintahir2025/neuroscript-ai.git
cd neuroscript-ai

# Install dependencies and build generated code
flutter pub get
dart run build_runner build --delete-conflicting-outputs

# Launch the app on a connected Android/iOS device or emulator
flutter run
```

### 2. Run the Backend Proxy Server

Create `server/.env` from the example, then replace its placeholder with a local proxy key:

```powershell
Copy-Item server/.env.example server/.env
```

```bash
docker compose --env-file server/.env -f server/docker-compose.yml up --build
```

The proxy listens on `http://localhost:5000`. Its endpoint is available for M3 API work and tests; the capture/review UI does not call it.

### 3. Run Automated Tests

```bash
# Run the Flutter unit, widget, and contract test suite
flutter test

# Run C# backend proxy tests
dotnet test server/NeuroScriptProxy/NeuroScriptProxy.sln
```

---

## Milestone Status

| Milestone | Target | Description | Status | Reference |
| :--- | :--- | :--- | :--- | :--- |
| **M1** | Month 1 | Architecture, Requirements, Contracts & Seed Units | **Completed** | [docs/ROADMAP.md](docs/ROADMAP.md#m1-foundations--core-data-contracts) |
| **M2** | Month 2 | Encrypted Database (sqlite3mc) & Spaced Repetition | **Completed** | [docs/ROADMAP.md](docs/ROADMAP.md#m2-encrypted-persistence--spaced-repetition) |
| **M3** | Month 3 | Optical Capture, Isolate Preprocessing & OCR Editor | **Completed** | [docs/ROADMAP.md](docs/ROADMAP.md#m3-optical-capture-preprocessing--transcription-editor) |

M4 and later milestones remain future project scope. Future technologies are tracked in [docs/TECH_STACK.md](docs/TECH_STACK.md).

---

## Privacy & Security Summary

* **Local-First Encrypted Storage:** All student notes, transcripts, lessons, and flashcards are encrypted on disk with AES-256 via `sqlite3mc` in SQLCipher-compatible mode. Verified in `test/encryption_verification_test.dart`.
* **Platform Secure Storage:** The 256-bit database key is stored through `flutter_secure_storage`; physical hardware backing is NOT TESTED YET.
* **Transcript Confirmation:** Confirmed text is stored locally with a SHA-256 document hash. The M1–M3 mobile UI does not submit note content to the proxy or generate a study unit from that scan.

*For comprehensive architecture and threat analysis, see [docs/PRIVACY_AND_SECURITY.md](docs/PRIVACY_AND_SECURITY.md).*

---

## Accessibility Design Summary

NeuroScript AI provides three evidence-informed profiles created from neurodiversity accessibility literature:

1. **ADHD:** High-contrast focus palette (`#3F51B5`), dopamine feedback animations, strict 5-card micro-session limits to mitigate executive dysfunction and fatigue.
2. **Dyslexia:** Anti-glare warm cream canvas (`#FBF8EE`), relaxed line spacing (1.6), increased letter tracking (+0.6), high-contrast text (`#2B2D42`).
3. **Autism:** Calm low-arousal palette (`#3D6B7A`, `#EEF3F4`), predictable linear navigation, reduced motion toggle to eliminate unexpected sensory visual transitions.

*Compliance Note:* All theme color combinations pass WCAG 2.1 AA contrast requirements ($\ge 4.5:1$), verified in `test/theme_wcag_test.dart`. The UI supports up to $2.0\times$ system text scaling without overflow, verified in `test/golden_test.dart`. Formal clinical evaluation with professional educational psychologists is in progress ([docs/EXPERT_REVIEW.md](docs/EXPERT_REVIEW.md)).

---

## Known Limitations

1. **Hardware OCR Benchmarks:** Automated tests execute in CI and emulators, but physical hardware execution benchmarks across consumer device matrices are **NOT MEASURED YET** ([docs/DEVICE_VERIFICATION_MATRIX.md](docs/DEVICE_VERIFICATION_MATRIX.md)).
2. **Scanned-note generation:** The M1–M3 app saves reviewed transcripts only; generated study units from scans are planned for a later milestone.
3. **Clinical Validation:** Profiles follow published accessibility design principles, but formal psychological efficacy trials are **NOT COMPLETED YET**.

---

## Team & Academic Metadata

* **Institution:** Department of Computer Science, University of Engineering & Technology (UET) Taxila
* **Course:** CS-400 Final Year Project (Academic Year 2026–2027)
* **Supervisor:** Mr. Awais Mehmood
* **Authors:**
  * **Zain Tahir** (23-CS-115) – Architecture, Database, Mobile Client & Backend Proxy
  * **Ujala Sahar** (23-CS-135) – UI/UX Design System, Accessibility & Testing

---

## Documentation Quick Links

* [Documentation Index](docs/README.md)
* [Full Project Guide and File Index](docs/PROJECT_GUIDE.md)
* [System Architecture](docs/ARCHITECTURE.md)
* [Database Schema & ER Model](docs/DATA_MODEL.md)
* [Proxy API Specification](docs/API.md)
* [Privacy & Security Architecture](docs/PRIVACY_AND_SECURITY.md)
* [Accessibility Design Specification](docs/ACCESSIBILITY_DESIGN.md)
* [Student User Guide](docs/USER_GUIDE.md)
* [Developer Setup & Contributing](docs/DEVELOPMENT.md)
* [Testing Guide & Metrics](docs/TESTING.md)
* [Project Roadmap M1–M6](docs/ROADMAP.md)
* [Evaluation & Traceability Matrix](docs/EVALUATION.md)
* [Expert Review Protocol](docs/EXPERT_REVIEW.md)
* [Glossary](docs/GLOSSARY.md) & [FAQ](docs/FAQ.md)
* [Manual / Hardware Action Items](docs/MANUAL_TODO.md)

---

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
