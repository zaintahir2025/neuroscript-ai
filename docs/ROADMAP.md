# Milestone Roadmap

This roadmap summarizes the implementation recorded in the repository. “Complete” means that the corresponding M1–M3 code and documentation are present; it does not mean that all platforms or intended users have evaluated the feature. Future work remains planned until it is implemented and supported by evidence.

## M1: Foundations and requirements

**Repository status: Complete.** The project includes the Flutter app foundation, profile selection and themes, study-data contracts, bundled study units, and initial requirements documentation.

## M2: Local study and persistence

**Repository status: Complete.** The app includes a Drift data layer, local encrypted SQLite configuration, bundled study content, flashcard review scheduling, concept maps, and progress views. Automated tests cover selected database, scheduler, and interface behavior. Physical-device storage and student outcomes are NOT TESTED YET / NOT MEASURED YET.

## M3: December — capture, transcript review and demo lessons

**Implementation in progress.** The app includes camera/gallery intake, a pure-Dart preprocessing pipeline, on-device Google ML Kit text recognition, an editable transcript, duplicate detection, and local transcript storage. The optional demo request in Saved scans calls the ASP.NET Core mock and saves a validated response as a labeled study set. The shared offline APK omits the proxy key. Hosted deployment, the physical camera journey and iOS are NOT TESTED YET. Handwriting accuracy is NOT MEASURED YET.

The current image pipeline differs from some methods named in the original proposal. See [ADR-005](adr/ADR-005-pure-dart-image-preprocessing.md) and [FR-02](requirements.md) for the implemented method and evaluation limits.

## M4: Study material generation and validation

**Partly implemented.** Gemini lesson creation and tutoring validate response shape and citation bounds. Optional Android offline mode retrieves passages. Semantic validation, model-generated offline lessons and automatic retry queues remain open.

## M5: Accessibility and quality review

**Partly implemented.** Read aloud, voice typing, support check-ins and profile-based study styles are available. Voice quality and accessibility with students are NOT MEASURED YET.

The current project focuses on dyslexia, ADHD, and autism. Any expansion to additional disability groups requires its own requirements and student-centered review; it is not part of the current M1–M3 implementation.

## M6: Evaluation and handover

**In progress.** The [setup and acceptance guide](STUDY_ASSISTANT.md) covers handover. Physical-device tests and approved student evaluation are NOT TESTED YET.

## Evidence and release practice

- Report a test or build result only with output from the relevant revision.
- Store benchmark, OCR accuracy, and device-validation logs under `docs/evidence/` before reporting measurements.
- Keep implementation status separate from planned requirements and evaluation targets.
- See [EVALUATION.md](EVALUATION.md), [DEVICE_VERIFICATION_MATRIX.md](DEVICE_VERIFICATION_MATRIX.md), and [TECH_STACK.md](TECH_STACK.md) for the current evidence boundary and planned technologies.
