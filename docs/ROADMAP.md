# NeuroScript AI Milestone Execution Roadmap

This document outlines the six-milestone project lifecycle (M1 through M6), detailing verified deliverables, current status, demonstration statements, and remaining work items.

---

## Roadmap Overview

```mermaid
timeline
    title NeuroScript AI Milestone Trajectory
    section Completed
        M1 : Project Foundations : SRS, Personas, JSON Contracts & Seed Units
        M2 : Encrypted Persistence : sqlite3mc AES-256, Drift ORM & 5-Box Leitner SRS
        M3 : Optical Ingestion : Camera Viewfinder, Isolate Image Preprocessing & OCR Editor
    section Active
        M4 : AI Synthesis and Grounding : Planned
    section Future
        M5 : Semantic Synthesis : all-MiniLM-L6-v2 Embeddings : Vector Clustering
        M6 : Clinical Evaluation : flutter_tts Audio Narration : Psychologist Clinical Trials
```

---

## M1: Foundations & Core Data Contracts

* **Target Window:** Month 1
* **Status:** **Completed**
* **Goals:**
  * Define comprehensive System Requirements Specification (`docs/requirements.md`) covering FR-01 through FR-15 and NFR-01 through NFR-08.
  * Establish evidence-based neurodivergent personas for ADHD, Dyslexia, and Autism (`docs/personas.md`).
  * Author and freeze universal lesson schema (`docs/contracts/lesson.schema.json`) and OpenAPI 3.0 specification (`docs/contracts/proxy-api.openapi.yaml`).
  * Curate three author-written academic seed units under `assets/seed/`.
* **Demonstration Statement:**
  * *"The repository contains frozen JSON contracts, schema validation unit tests, and three complete seed units across distinct academic subjects."*
* **Verification Evidence:**
  * `test/seed_contract_test.dart` passes contract validation.

---

## M2: Encrypted Persistence & Spaced Repetition

* **Target Window:** Month 2
* **Status:** **Completed**
* **Goals:**
  * Implement local relational database with Drift ORM over `sqlite3mc` (SQLite3MultipleCiphers 3.9.1).
  * Enforce SQLCipher-compatible mode (`PRAGMA cipher = 'sqlcipher'`) with fail-closed cryptographic verification.
  * Store 256-bit AES database key securely in Android KeyStore / iOS Keychain via `FlutterSecureStorage`.
  * Implement deterministic 5-box Leitner spaced repetition scheduler (`lib/services/leitner_scheduler.dart`).
  * Implement 2D interactive canvas concept map with pinch-to-zoom gestures.
* **Demonstration Statement:**
  * *"The app opens its encrypted local database, loads seed study sets, schedules card reviews with a 5-box Leitner algorithm, and visualizes concepts on a 2D interactive canvas."*
* **Verification Evidence:**
  * `test/encryption_verification_test.dart` (asserts DB file header is not plaintext and wrong keys fail).
  * `test/cascade_delete_test.dart` (asserts referential integrity and cascading deletes).

---

## M3: Optical Capture, Preprocessing & Transcription Editor

* **Target Window:** Month 3
* **Status:** **Completed**
* **Goals:**
  * Implement camera viewfinder with rectangular framing guide and multi-page capture counter (up to 5 pages).
  * Implement gallery image picker for importing existing lecture photos.
  * Build pure-Dart background-isolate image preprocessor (`lib/services/image_preprocessor.dart`) performing bounded resize, grayscale conversion, contrast adjustment, Gaussian smoothing, and coarse-to-fine horizontal projection tilt estimation with optional deskew. It is not CLAHE.
  * Integrate Google ML Kit Text Recognition (`google_mlkit_text_recognition`) with deterministic 1-based line numbering (`L1`, `L2`, ...).
  * Implement full-screen OCR review editor permitting inline typo corrections, line merging, insertion, and deletion.
  * Implement SHA-256 document hashing to prevent duplicate confirmed transcript storage.
  * Implement the ASP.NET Core proxy scaffold with authentication, request validation, rate limiting, and a deterministic mock provider. The current mobile capture/review UI does not call it.
  * **Implementation difference:** The proposal's FR-02 mentions OpenCV/CLAHE/adaptive thresholding; the current code uses the pure-Dart pipeline described above. Comparative OCR results and real-device performance are NOT MEASURED YET.
* **Demonstration Statement:**
  * *"The student can photograph up to 5 pages or import photos, preprocess them, inspect and edit numbered OCR text, and save the confirmed transcript locally."*
* **Verification Evidence:**
  * `test/phase3_widget_test.dart` (widget tests for capture, gallery, and editor behavior).
  * `test/document_hash_test.dart` (hashing and deduplication tests).
  * Real emulator screenshots captured in `docs/images/`.

---

## M4 — AI Integration and Validation

**Status:** Planned; not included in the current M1–M3 runtime.

- **M4A: Gemini proxy provider.** Add server-side AI generation behind the M3 proxy. Keep provider credentials in server environment configuration.
- **M4B: Grounding verification.** Add and measure a source-checking method before presenting generated cards as supported by source lines.
- **M4C: On-device SLM.** Evaluate a local model runtime and supported model size for offline generation.

## M5 — Accessibility Features and Quality Assurance

**Status:** Planned; not included in the current runtime.

- Add read-aloud/TTS and Simplify mode as specified by the proposal.
- Complete the accessibility audit and address findings.

## M6 — Finalisation and Evaluation

**Status:** Planned; not included in the current runtime.

- Complete user acceptance testing, SUS evaluation, final academic documentation, and project handover.
- Record any psychologist/user evaluation using the prepared instruments. Outcomes remain NOT MEASURED YET until collected.
