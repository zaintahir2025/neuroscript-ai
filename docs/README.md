# Documentation Index

> Current version: **0.8.0**. Approved cloud backend: **Supabase** (Auth, Postgres, Storage, Edge Functions), per ADR-007. Start with [Final implementation report](FINAL_IMPLEMENTATION_REPORT.md), then [Testing report](TESTING_REPORT.md) and [Requirements](requirements.md). Some older docs and evidence logs retain historical milestone details; where they conflict with 0.8.0 docs, the 0.8.0 docs and current `docs/evidence/` win.

Date: 2026-12-31, version 0.8.0. NeuroScript AI is a privacy-first, AI-powered learning assistant for students with different learning needs in school, college, university and inclusive education, initially focusing on ADHD, autism and dyslexia. Profiles are optional study preferences, not diagnoses.

## Core documents

- [Architecture](ARCHITECTURE.md): app layers, AI routing, approved Supabase backend, security boundaries.
- [Technical stack](TECH_STACK.md): actual dependencies and versions.
- [Requirements](requirements.md): functional and non-functional requirements and status.
- [Accessibility design](ACCESSIBILITY_DESIGN.md): profiles and combinable preferences.
- [AI fallback architecture](AI_FALLBACK_ARCHITECTURE.md): Edge Function / personal Gemini → on-device model → coach routing.
- [API](API.md): Edge Function `ai-chat` contract, error codes, RPCs.
- [Local data model](DATA_MODEL.md): encrypted Drift tables and Supabase tables.
- [Privacy and security](PRIVACY_AND_SECURITY.md): data flows and limits.
- [Installation and user guide](STUDY_ASSISTANT.md): APK install, first run, offline model download.
- [Development setup](DEVELOPMENT.md): source build and Supabase commands.
- [Deployment guide](DEPLOYMENT_GUIDE.md): Supabase migrations, Edge Function deploy and APK build.
- [Testing report](TESTING_REPORT.md) and [evaluation limits](EVALUATION.md).
- [Device verification matrix](DEVICE_VERIFICATION_MATRIX.md).
- [Security audit](SECURITY_AUDIT.md).
- [Performance report](PERFORMANCE_REPORT.md) (historical backend mock load test).
- [Milestone status](ROADMAP.md).
- [Diagrams](diagrams/architecture.md).
- [Architecture Decision Records](adr/ADR-007-supabase-edge-functions-approved.md).
- [Evidence logs](evidence/).

## Project-level notices

- [README](../README.md)
- [Third-party notices](../THIRD_PARTY_NOTICES.md)
- [Repository integration report](../REPOSITORY_INTEGRATION_REPORT.md)
- [Changelog](../CHANGELOG.md)
- [Security policy](../SECURITY.md)

## Historical records

- `docs/proposal/README.md` and the proposal/midterm PDFs are frozen planning documents and are not edited to hide architecture changes.
- The ASP.NET Core source and tests are preserved in Git branch `archive/aspnet-core` and tag `archive-aspnet-core-0.7.0` (commit `e425560`).
- Older files under `adr/`, `proposal/`, `handover/` and timestamped `evidence/` are historical records. Where they describe older builds, seeds, OCR screens, bundled models or the ASP.NET Core proxy, they do not describe version 0.8.0.
