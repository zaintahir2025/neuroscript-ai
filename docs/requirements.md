# System Requirements

Date: 2026-12-31. NeuroScript AI is a privacy-first, AI-powered assistive learning application for students with diverse learning needs in inclusive educational settings, initially focusing on ADHD, autism and dyslexia. It supports school, college, university and other learning environments. It is not a diagnostic, clinical or therapeutic tool. Profiles are optional presentation preferences, not diagnoses.

## Functional requirements (current 0.6.0 app)

| ID | Requirement | Current status |
|---|---|---|
| FR-01 | Chat with an AI study assistant using the learner's notes as text, PDF text or photo OCR text. | Implemented; PDF/photo flows on device, accuracy NOT MEASURED YET. |
| FR-02 | Read text from photos on the device with Google ML Kit; read text from PDFs on the device. | Implemented; scanned PDFs may yield little text; handwriting accuracy NOT MEASURED YET. |
| FR-03 | Give an honest source label for each reply: Gemini, proxy, on-device model or on-device coach. | Implemented and unit-tested with fake clients. |
| FR-04 | Route online AI first when configured, then on-device Qwen for English, then the rule-based coach. | Implemented and tested with fake clients; real download/inference on a physical phone NOT TESTED YET. |
| FR-05 | Provide immediate offline use without a server, laptop, account or developer tools. | Rule-based coach works offline by design; Qwen works after first download; emulator offline check in evidence; physical device NOT TESTED YET. |
| FR-06 | Offer General, ADHD, Dyslexia and Autism presets plus independent text size, line spacing, letter spacing, reading ruler, focus mode, high contrast, reduced motion and reply language. | Implemented; 34 Flutter tests include preference and theme checks; physical visual review NOT TESTED YET. |
| FR-07 | Support read-aloud with speed/passage highlighting and user-started dictation. | Implemented using device services; device speech NOT TESTED YET. |
| FR-08 | Store chat history and preferences encrypted on the device and allow deletion. | Implemented in Drift/sqlite3mc; repository tests cover persistence; physical keystore and deletion NOT TESTED YET. |
| FR-09 | Keep backend stateless, validate requests, protect Gemini credentials, limit rate/body size and return RFC 7807 errors. | Implemented and covered by backend tests; deployed proxy NOT TESTED. |
| FR-10 | Validate generated lesson schema, citations and conservative lexical source support before acceptance. | Implemented on backend for Gemini lessons; lexical only, not semantic grounding. |
| FR-11 | Do not send disability category labels to the AI provider; use style instructions only. | Implemented; tested in backend chat test. |

## Non-functional requirements

| ID | Area | Target | Status |
|---|---|---|---|
| NFR-01 | Privacy | Local encrypted storage; minimal data; no ads/analytics/accounts | Code implemented; physical keystore NOT TESTED YET. |
| NFR-02 | Portability | One standalone universal Android APK; no developer tools needed | Release APK built and emulator-checked; physical phone NOT TESTED YET. |
| NFR-03 | Accessibility | Adjustable presentation, semantics, reduced motion, large touch targets | Implemented controls; full audit/conformance NOT MEASURED YET. |
| NFR-04 | Security | No embedded reusable proxy key or Gemini key in public APK; secrets in server env | Inspected in final audit; see `SECURITY_AUDIT.md`. |
| NFR-05 | Performance | Reasonable backend and app response | Backend mock load test in `PERFORMANCE_REPORT.md`; mobile Qwen speed on phone NOT MEASURED YET. |
| NFR-06 | Quality | Format, analyze, tests, builds | Results recorded in `TESTING_REPORT.md` and `docs/evidence/`. |

## Out of scope

Clinical assessment, diagnosis, parent/teacher surveillance, advertising, behaviour tracking, cloud sync, mandatory accounts, external databases, AAC boards, visual schedules and paid AI services.
