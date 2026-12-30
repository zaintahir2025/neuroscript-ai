# Documentation Index

Date: 2026-12-31, version 0.6.0. NeuroScript AI is a privacy-first, AI-powered assistive learning app for students with diverse learning needs in inclusive education, initially focusing on ADHD, autism and dyslexia. Profiles are optional presentation preferences, not diagnoses.

## Core documents

- [Architecture](ARCHITECTURE.md): app layers, AI routing, backend, security boundaries.
- [Technical stack](TECH_STACK.md): actual dependencies and versions.
- [Requirements](requirements.md): functional and non-functional requirements and status.
- [Accessibility design](ACCESSIBILITY_DESIGN.md): profiles and combinable preferences.
- [AI fallback architecture](AI_FALLBACK_ARCHITECTURE.md): online → on-device model → coach routing.
- [API](API.md): backend routes, validation, errors and security.
- [Local data model](DATA_MODEL.md): encrypted Drift tables and deletion.
- [Privacy and security](PRIVACY_AND_SECURITY.md): data flows and limits.
- [Installation and user guide](STUDY_ASSISTANT.md): APK install, first run, offline model download.
- [Development setup](DEVELOPMENT.md): source build and proxy commands.
- [Deployment guide](DEPLOYMENT_GUIDE.md): optional proxy deployment.
- [Testing report](TESTING_REPORT.md) and [evaluation limits](EVALUATION.md).
- [Device verification matrix](DEVICE_VERIFICATION_MATRIX.md).
- [Security audit](SECURITY_AUDIT.md).
- [Performance report](PERFORMANCE_REPORT.md) (backend mock load test).
- [Milestone status](ROADMAP.md).
- [Diagrams](diagrams/inclusive_learning.md).
- [Evidence logs](evidence/).

## Project-level notices

- [README](../README.md)
- [Third-party notices](../THIRD_PARTY_NOTICES.md)
- [Repository integration report](../REPOSITORY_INTEGRATION_REPORT.md)
- [Changelog](../CHANGELOG.md)
- [Security policy](../SECURITY.md)

Older files under `adr/`, `proposal/`, `handover/` and timestamped `evidence/` are historical records. Where they describe older builds, seeds, OCR screens or bundled models, they do not describe version 0.6.0.
