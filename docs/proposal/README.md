# Proposal and Milestone Plan

NeuroScript AI's purpose is to be a mobile learning assistant for university students with dyslexia, ADHD, or autism. The initial project scope focuses on these three groups; support for additional disabilities is future scope. The proposal PDF linked below is the frozen planning document. Where it differs from the current code, use the current implementation docs and mark unverified behavior clearly.

## Project metadata

- **Project title:** NeuroScript AI: Privacy-First Study Application for Neurodivergent Learners (ADHD, Dyslexia, Autism)
- **Team:** Zain Tahir (23-CS-115) and Ujala Sahar (23-CS-135)
- **Supervisor:** Mr. Awais Mehmood
- **Course:** CS-400 Final Year Project (2026–2027)
- **Department:** Department of Computer Science, University of Engineering & Technology Taxila

## Frozen planning document

The proposal and milestone execution plan is available as [NeuroScript AI Milestone Execution Plan](../NeuroScript_AI_Milestone_Execution_Plan.pdf). It records the original plan and may describe technologies or requirements that have changed. It has not been revised as part of the current documentation cleanup.

## Repository implementation status

| Milestone | Planned area | Repository status |
| --- | --- | --- |
| M1 | Requirements, contracts, architecture, app foundation, and seed study units | Complete in repository; see [requirements](../requirements.md) and [evaluation traceability](../EVALUATION.md). |
| M2 | Local study workflow, persistence, review, and concept maps | Complete in repository; see [architecture](../ARCHITECTURE.md) and [data model](../DATA_MODEL.md). |
| M3 | Note capture and transcript review | Complete in repository: capture, OCR, transcript review, saved scans and optional online generation after consent. |
| M4 | AI integration and validation | Partly implemented: Gemini lessons and tutor (proxy or direct from the phone), on-device grounding validator v1, bundled Qwen3 0.6B offline lessons and fallback, and advisory MiniLM note comparison exist. Validator calibration and model accuracy are NOT MEASURED YET. A retry queue is NOT IMPLEMENTED. |
| M5 | Accessibility and QA | Partly implemented: read aloud, dictation, profiles, study styles, Simplify and self-paced practice exist. Physical-device accessibility checks and student evaluation are NOT DONE. |
| M6 | Finalisation and documentation | Not complete: user acceptance testing, physical-device tests and a release signing key are NOT DONE. The report, manual, poster, slides and demo video are present in [handover](../handover/REPORT.md) and [STUDY_ASSISTANT.md](../STUDY_ASSISTANT.md). |

Open milestone items are listed in [ROADMAP.md](../ROADMAP.md). Student outcomes are NOT MEASURED YET.

Milestone status describes the repository, not results from student evaluation or physical-device testing. See [ROADMAP.md](../ROADMAP.md) and [DEVICE_VERIFICATION_MATRIX.md](../DEVICE_VERIFICATION_MATRIX.md) for remaining work and limits.
