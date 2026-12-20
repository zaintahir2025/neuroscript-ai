# Documentation Index

NeuroScript AI is a mobile learning assistant for university students with dyslexia, ADHD, or autism. The initial project scope focuses on these three groups; support for additional disabilities is future scope. The documents below describe the current M1–M3 implementation, project requirements, and evaluation limits. Profile presets are interface options; they are not diagnoses or evidence of clinical or educational benefit.

## Start here

| Document | Purpose |
| --- | --- |
| [Accessibility and learner profiles](ACCESSIBILITY_DESIGN.md) | Current profile settings, general accessibility controls, and limits of available evidence. |
| [System requirements](requirements.md) | Functional and non-functional requirements, including planned work. |
| [Illustrative learner profiles](personas.md) | Hypothetical design prompts, not user research findings. |
| [Milestone roadmap](ROADMAP.md) | Repository status for M1–M3 and remaining project milestones. |
| [Evaluation traceability](EVALUATION.md) | Links between current implementation, tests, and unverified claims. |

## Engineering reference

| Document | Purpose |
| --- | --- |
| [Architecture](ARCHITECTURE.md) | Mobile app layers, current scan flow, local storage, and separate proxy. |
| [Data model](DATA_MODEL.md) | Drift tables, relationships, migrations, and database limits. |
| [API specification](API.md) | Standalone ASP.NET Core proxy endpoints and request boundaries. |
| [Privacy and security](PRIVACY_AND_SECURITY.md) | Mobile data flow, encrypted local storage, and proxy boundary. |
| [Technical stack](TECH_STACK.md) | Current dependencies and planned technologies. |
| [Development setup](DEVELOPMENT.md) | SDKs, project commands, and repository conventions. |
| [Testing guide](TESTING.md) | Test file coverage and checks that remain outstanding. |
| [Device verification matrix](DEVICE_VERIFICATION_MATRIX.md) | Platform configuration and physical-device test status. |
| [Local database guide](../lib/data/database/README.md) | Database implementation details for contributors. |

## Architecture decisions and contracts

- [ADR-001: Drift ORM](adr/ADR-001-drift-orm.md)
- [ADR-002: Riverpod state management](adr/ADR-002-riverpod-state-management.md)
- [ADR-003: Leitner review scheduler](adr/ADR-003-leitner-srs-engine.md)
- [ADR-004: sqlite3mc encryption](adr/ADR-004-sqlite3mc-encryption-migration.md)
- [ADR-005: Pure-Dart image preprocessing](adr/ADR-005-pure-dart-image-preprocessing.md)
- [Lesson JSON schema](contracts/lesson.schema.json)
- [Proxy OpenAPI contract](contracts/proxy-api.openapi.yaml)
- [Future persistence planning sketch](schema.sql) — not part of the current database; review its header before use.
- [Architecture diagram](diagrams/architecture.md)
- [Database relationship diagram](diagrams/database_er.md)
- [Sequence diagrams](diagrams/sequence_diagrams.md)
- [OCR fixture notes](testdata/ocr/README.md)
- [Project proposal and milestone plan](proposal/README.md)

The repository also contains a frozen [milestone execution plan PDF](NeuroScript_AI_Milestone_Execution_Plan.pdf). It records proposal planning and may describe technologies that differ from the current implementation; use the current engineering documents above for M1–M3 behavior.
