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

## Approved architecture change (2026-12-31)

The FYP supervisor officially approved migrating the cloud backend from ASP.NET Core to **Supabase Edge Functions**. Microsoft Azure and separately hosted ASP.NET Core services are no longer required. The current architecture is recorded in [ADR-007](../adr/ADR-007-supabase-edge-functions-approved.md) and [ARCHITECTURE.md](../ARCHITECTURE.md). The frozen proposal PDF and midterm report are preserved unchanged for academic traceability; the earlier ASP.NET Core source is preserved in Git history at branch `archive/aspnet-core` and tag `archive-aspnet-core-0.7.0` (commit `e425560`).

## Repository implementation status

| Milestone | Planned area | Repository status |
| --- | --- | --- |
| M1 | Requirements, contracts, architecture, app foundation, and seed study units | Complete in repository; see [requirements](../requirements.md) and [evaluation traceability](../EVALUATION.md). |
| M2 | Local study workflow, persistence, review, and concept maps | Complete in repository; see [architecture](../ARCHITECTURE.md) and [data model](../DATA_MODEL.md). |
| M3 | Note capture and transcript review | Complete in repository: capture, OCR, transcript review, saved scans and optional online generation after consent. |
| M4 | AI integration and validation | Partly implemented in 0.8.0: managed cloud AI through the approved Supabase Edge Function `ai-chat` (signed-in users, server-side Gemini key, per-user rate limit), optional personal Gemini key, on-device Qwen3 0.6B fallback, deterministic OfflineStudyCoach and client grounding/validation checks. Hosted Edge Function deploy and live calls are NOT TESTED YET; a retry queue is NOT IMPLEMENTED. Earlier .NET proxy source is archived (ADR-007). |
| M5 | Accessibility and QA | Partly implemented: read aloud, dictation, profiles, study styles, Simplify and self-paced practice exist. Physical-device accessibility checks and student evaluation are NOT DONE. |
| M6 | Finalisation and documentation | Not complete: user acceptance testing, physical-device tests and a release signing key are NOT DONE. The report, manual, poster, slides and demo video are present in [handover](../handover/REPORT.md) and [STUDY_ASSISTANT.md](../STUDY_ASSISTANT.md). |

Open milestone items are listed in [ROADMAP.md](../ROADMAP.md). Student outcomes are NOT MEASURED YET.

Milestone status describes the repository, not results from student evaluation or physical-device testing. See [ROADMAP.md](../ROADMAP.md) and [DEVICE_VERIFICATION_MATRIX.md](../DEVICE_VERIFICATION_MATRIX.md) for remaining work and limits.
