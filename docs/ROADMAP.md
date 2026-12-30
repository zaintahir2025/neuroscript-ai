# Milestone Status

Date: 2026-12-31. This records the repository state for version 0.6.0. "Implemented" means code is present; it does not mean physical-device or user outcomes are verified. Evidence is under `docs/evidence/`.

| Milestone | Status | Notes |
|---|---|---|
| M1 Foundations and requirements | Complete in repository | Flutter app, profiles, themes, docs, requirements. |
| M2 Local study and persistence | Complete in repository | Encrypted Drift database, profiles, chat history, data deletion helpers. Physical keystore NOT TESTED YET. |
| M3 Capture and notes | Partly present | PDF text extraction and ML Kit on-device image OCR feed chat attachments. Older camera capture/OCR review screens were removed in the chat-first simplification. Device OCR accuracy NOT MEASURED YET. |
| M4 AI study support and validation | Implemented for chat scope | Gemini direct/proxy routing, Qwen on-device fallback (English), rule-based coach, multilingual replies, backend validation with conservative lexical source support. Live Gemini NOT TESTED; physical Qwen NOT TESTED YET. |
| M5 Accessibility and quality | Implemented for chat scope | General/ADHD/Dyslexia/Autism presets, combinable spacing/reading ruler/focus mode/high contrast/reduced motion, read-aloud, dictation. Automated tests pass; accessibility audit NOT MEASURED YET. |
| M6 Release and handover | Partly complete | Cleanup, single universal release APK, security audit, GitHub sync and release notes. Physical-device matrix, approved student evaluation, production signing key and deployed proxy remain open. |

## Open items for FYP evaluation

- Physical Android device: install from package file, first-run download, offline Qwen inference, memory gate, camera/OCR, TTS/STT, keystore, reading ruler/focus mode visual check.
- iOS build and device checks (not possible on the Windows host).
- User evaluation with consent (no participant data collected in this repository).
- Production release keystore and deployed HTTPS proxy with real secrets (not created here; current APK uses the existing debug signing key for in-place update compatibility).
- Live Gemini quota/safety testing.
