# System Requirements

NeuroScript AI's purpose is to be a learning assistant for university students with dyslexia, ADHD, or autism. The initial project scope focuses on these three groups; support for additional disabilities is future scope, not a current capability. These requirements distinguish implemented behavior from later work. A requirement marked implemented describes code in the repository; it does not mean that user benefit, clinical suitability, or physical-device behavior has been demonstrated.

## Functional requirements

| ID | Requirement | Priority | Milestone | Current status |
| --- | --- | --- | --- | --- |
| FR-01 | Let a student capture or select up to five note images for transcription. | Must | M3 | Implemented in the mobile client; physical-device camera/gallery behavior is NOT TESTED YET. |
| FR-02 | Preprocess selected images using the current pure-Dart resize, grayscale, contrast, smoothing, and tilt-estimation pipeline in a background isolate. | Must | M3 | Implemented. The current pipeline does not implement CLAHE or adaptive thresholding; comparative OCR benefit is NOT MEASURED YET. |
| FR-03 | Recognize Latin-script text on device with Google ML Kit and present ordered transcript lines. | Must | M3 | Implemented; real handwriting accuracy is NOT MEASURED YET. |
| FR-04 | Let the student review and edit recognized lines, then save the confirmed transcript locally with duplicate detection. | Must | M3 | Implemented. Saving a transcript does not generate a study unit. |
| M3 demo | Allow an explicitly approved mock lesson request on configured builds and save valid cards with references. | Must | M3 | Hosted end-to-end journey NOT TESTED YET. |
| FR-05 | Generate structured study material from confirmed note text through the ASP.NET Core proxy. | Must | M4 | Implemented for the mock and optional Gemini providers. Requires consent in configured builds; the Gemini API key stays on the server. Semantic grounding is NOT IMPLEMENTED. |
| FR-06 | For any generated material, attach source references and check generated content against the cited source before presenting it as source-grounded. | Must | M4 | Partly implemented: server and client check response shape and citation line bounds. Semantic source-support scoring is NOT IMPLEMENTED; its accuracy and suitability are NOT MEASURED YET. |
| FR-07 | Define and evaluate a policy for handling generated items that do not meet source-support checks. | Must | M4 | NOT IMPLEMENTED. Only structurally invalid responses are rejected; no source-support threshold has been validated. |
| FR-08 | Show available source-line references for study cards and concept-map items. | Must | M2 | Implemented for bundled study material where references are present. |
| FR-09 | Schedule flashcard review with the current five-box Leitner intervals. | Must | M2 | Implemented; this does not establish improved learning outcomes. |
| FR-10 | Display and support navigation of concept maps. | Must | M2 | Implemented. |
| FR-11 | Evaluate an optional offline study-material generation approach. | Should | M4 | Partly implemented: optional Android offline passage selection uses llamadart with Qwen2.5 0.5B. Model-generated offline lessons are NOT IMPLEMENTED; accuracy is NOT MEASURED YET. |
| FR-12 | Evaluate whether failed future generation requests should be saved for later retry. | Should | M4 | NOT IMPLEMENTED; there is no `PendingJobs` table in the current database. A planning-only SQL sketch is retained in [schema.sql](schema.sql). |
| FR-13 | Provide selectable presentation profiles for dyslexia, ADHD, and autism, plus general text scaling, high-contrast, and reduced-motion settings. | Must | M1–M3 | Implemented. The profiles are optional presentation presets; their effect on students is NOT MEASURED YET. |
| FR-14 | Provide optional read-aloud support for study content. | Should | M5 | Implemented with device speech, pause, speed control and progress highlighting where available. Physical speech behavior is NOT TESTED YET. |
| FR-15 | Provide an optional plain-language rewrite that a student can choose when useful. | Should | M5 | Implemented as selectable Plain words, Small steps and Literal explanation styles in the Study assistant. It is not a treatment or a substitute for source text; benefit is NOT MEASURED YET. |

## Non-functional requirements and evaluation targets

The following are project targets, not measured results. Current evidence and limits are recorded in [EVALUATION.md](EVALUATION.md) and [TESTING.md](TESTING.md).

| ID | Area | Target | Status |
| --- | --- | --- | --- |
| NFR-01 | Privacy | Keep current note processing on device; protect locally stored data using the configured encrypted database and secure-storage key. | Code and automated checks exist; platform key storage behavior is NOT TESTED YET. |
| NFR-02 | Performance | Establish an acceptable capture-to-study-material response time after generation is implemented. | Capture-to-generation flow exists in configured builds; response time on a physical phone is NOT MEASURED YET. |
| NFR-03 | Offline use | Make bundled study material and local review available without a network connection. | Designed for local use; airplane-mode behavior is NOT TESTED YET. |
| NFR-04 | Accessibility | Review contrast, text scaling, control size, screen-reader behavior, and reduced-motion settings against applicable accessibility criteria. | Selected contrast and layout checks exist; full conformance and device audits are NOT TESTED YET. |
| NFR-05 | Proxy reliability | Return defined error responses for invalid, unauthorized, oversized, and rate-limited requests. | Proxy implementation and automated tests exist; deployed behavior is NOT TESTED YET. |
| NFR-06 | Usability | Conduct planned student evaluation and report the method and results, including any adopted usability target. | NOT MEASURED YET; no user evaluation results are recorded here. |
| NFR-07 | App size | Measure release package size and assess whether it meets the project target. | NOT MEASURED YET. |
| NFR-08 | Code quality | Run formatting, analysis, automated tests, and platform build checks through the project workflow. | CI workflow is configured; results for a particular revision must be taken from that run. |

## Intended use and boundaries

The app supports study tasks through selectable display settings, bundled material, flashcard review, concept maps, and note transcription. It does not diagnose dyslexia, ADHD, or autism, provide treatment, or guarantee improved academic performance. A profile should be treated as a changeable interface preference, since students' preferences differ.
