# System Requirements

Date: 2026-12-31. Version 0.8.0. NeuroScript AI is an inclusive, AI-powered learning assistant for students with different learning needs in school, college, university and other learning environments. Profiles are optional study preferences, not diagnoses.

## Functional requirements (0.8.0)

| ID | Requirement | Current status |
|---|---|---|
| FR-01 | Chat with an AI study assistant using text, PDF text or photo OCR text. | Implemented; OCR accuracy NOT MEASURED YET. |
| FR-02 | Read text from photos on device (Google ML Kit) and from PDFs on device. | Implemented; accuracy NOT MEASURED YET. |
| FR-03 | Honest source label on every reply (Supabase Edge Function, Gemini, on-device model, coach, safety). | Implemented and unit-tested. |
| FR-04 | Route cloud AI first when configured, then on-device Qwen for English, then rule-based coach. Safety blocks never fall back. | Implemented and unit-tested with fake clients; real device NOT TESTED YET. |
| FR-05 | Offline use without server, account, API key or developer tools. | Rule-based coach always works; Qwen works after download; device NOT TESTED YET. |
| FR-06 | General, ADHD, Dyslexia, Autism presets plus independent text size, line spacing, letter spacing, reading ruler, focus mode, high contrast, reduced motion, reply language. | Implemented; accessibility audit NOT MEASURED YET. |
| FR-07 | Read-aloud with speed and passage highlighting; voice dictation with editable transcript. | Implemented; only one reader speaks at a time; device speech NOT TESTED YET. |
| FR-08 | Encrypted local storage with deletion; per-account owner separation. | Implemented; physical keystore NOT TESTED YET. |
| FR-09 | Approved cloud AI backend is a stateless Supabase Edge Function (`ai-chat`): verifies signed-in JWT, validates input limits, protects the server key, enforces durable per-user rate limits, returns stable error codes. | Implemented in `supabase/functions/ai-chat/index.ts`; unit-tested client path; deployed/live NOT TESTED YET. |
| FR-10 | Validate generated answer structure and warn on unsupported claims. | Client grounding validator implemented; lexical only; hosted NOT TESTED YET. |
| FR-11 | Do not send disability labels to the AI provider. | Implemented and tested. |
| FR-12 | Optional account: email/password sign up, sign in, session restore, password reset, email change, sign out, guest mode. | Implemented in code; live Supabase auth NOT TESTED YET. |
| FR-13 | Student profile: display name, education level, class/semester, subjects, goals, explanation style, language. Editable, saved locally, pushed to account. | Implemented; live sync NOT TESTED YET. |
| FR-14 | Complete account deletion (auth user and owned data). | Implemented via `delete_my_account()` RPC + local owner clear; migration must be applied; live test NOT DONE. |
| FR-15 | Study Library for notes and study sets with search, create, edit, delete. | Implemented and repository-tested. |
| FR-16 | Interactive flashcards: explicit reveal, next/previous, progress, shuffle, read-aloud, review marks. | Implemented and widget-tested. |
| FR-17 | Interactive quiz: attempt before answer, model answer, self-check score, saved last check, retry. | Implemented and widget-tested; score is self-reported, not automated grading. |
| FR-18 | Concept map: meaningful tree relationships with pan/zoom and linear accessible alternative. | Implemented and widget-tested. |
| FR-19 | Assistant replies with study sections offer direct buttons to saved interactive tools. | Implemented; parser tested in English, Roman Urdu and Urdu. |
| FR-20 | Optional cloud synchronization of profile, preferences, notes, study sets, chats and messages. Pull-before-push, last-write-wins, no personal keys or model files. | Implemented; hosted migration and cross-device test NOT DONE. |
| FR-21 | AI Setup in one discoverable place with plain-language options and Skip for now. | Implemented; device visual review NOT TESTED YET. |
| FR-22 | Discoverable primary navigation Home, AI Chat, Study Library, Profile; Settings reachable contextually; nav visible at large text. | Implemented; nav widget-tested at 200%. |
| FR-23 | Managed cloud AI for signed-in users through the approved Supabase Edge Function `ai-chat`; guests stay offline or use an optional personal key. | Implemented and unit-tested with a fake client; hosted deployment and live request NOT TESTED YET. |
| FR-24 | Preserve the original proposal, midterm report and ASP.NET Core source in Git history for academic traceability. | Preserved: proposal/midterm files unchanged; ASP.NET Core at branch `archive/aspnet-core`, tag `archive-aspnet-core-0.7.0` (commit `e425560`). |

## Non-functional requirements

| ID | Area | Target | Status |
|---|---|---|---|
| NFR-01 | Privacy | Encrypted local data, minimal collection, no ads/analytics, guest mode | Code implemented; physical keystore NOT TESTED YET. |
| NFR-02 | Portability | One standalone universal Android APK | Build verified by metadata/signature; device install NOT TESTED YET. |
| NFR-03 | Accessibility | Adjustable presentation, semantics, reduced motion, large touch targets, nav survives large text | Implemented; full audit NOT MEASURED YET. |
| NFR-04 | Security | No embedded secret keys, RLS on all user tables, JWT-gated Edge Function, server-authorized account deletion | Implemented in code/migrations/function; live RLS and deployed function tests NOT DONE. |
| NFR-05 | Performance | Responsive UI and reasonable backend latency | Backend mock load test in `PERFORMANCE_REPORT.md`; 0.8.0 device performance NOT MEASURED YET. |
| NFR-06 | Quality | Format, analyze, tests, build | Recorded in `TESTING_REPORT.md` and evidence logs. |

## Out of scope in the current worktree

Leitner spaced-repetition scheduler, seed lesson JSON, dedicated camera capture screens, ONNX/MiniLM note comparison, iOS verification on a Windows host, paid AI services, ads.
