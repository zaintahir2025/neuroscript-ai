# Milestone Status

Date: 2026-12-31. This records the repository state for version 0.8.0 with the approved Supabase backend (ADR-007). "Implemented" means code is present; it does not mean physical-device or user outcomes are verified. Evidence is under `docs/evidence/`.

| Milestone | Status | Notes |
|---|---|---|
| M1 Foundations and requirements | Complete in repository | Flutter app, profiles, themes, docs, requirements. |
| M2 Local study and persistence | Complete in repository | Encrypted Drift database, profiles, chat history, notes, study sets, deletion helpers. Physical keystore NOT TESTED YET. |
| M3 Capture and notes | Implemented in library/chat | PDF text extraction and ML Kit on-device image OCR import into chat attachments and saved notes. Older dedicated camera capture screens remain removed. Device OCR accuracy NOT MEASURED YET. |
| M4 AI study support and validation | Implemented for chat scope | Approved Supabase Edge Function `ai-chat` for signed-in users, optional personal Gemini key, Qwen on-device fallback (English), rule-based coach, multilingual replies, client lexical source-support/validation checks. Hosted Edge Function deploy and live calls NOT TESTED YET; physical Qwen NOT TESTED YET. |
| M5 Accessibility and quality | Implemented for chat/library scope | Presets, combinable spacing/reading ruler/focus mode/high contrast/reduced motion, read-aloud, dictation; nav visible at 200%; interactive flashcards/quiz/mind map. 54 Flutter tests pass; accessibility audit NOT MEASURED YET. |
| M6 Release and handover | Partly complete | Version 0.8.0 adds optional Supabase auth/sync, account deletion RPC, profile editing, Study Library and the Edge Function backend. Migrations 0002/0003 and Edge Function deployment must be applied to hosted Supabase. Physical-device matrix, student evaluation and production signing key remain open. |

## Open items for FYP evaluation

- Hosted Supabase: `supabase db push` (migrations 0001–0003), set `GEMINI_API_KEY`, deploy `ai-chat`, then run live auth/sync/RLS/Edge AI/rate-limit/account-deletion tests.
- Deno local type check (CI runs `deno check supabase/functions/ai-chat/index.ts`; CI passed in run `52992845425`).
- Physical Android device: install from package file, first-run download, offline Qwen inference, memory gate, camera/OCR, TTS/STT, keystore, reading ruler/focus mode visual check.
- iOS build and device checks (not possible on the Windows host).
- User evaluation with consent (no participant data collected in this repository).
- Production release keystore (current APK uses the existing debug signing key for in-place update compatibility).
- Live Gemini quota/safety testing through the Edge Function.
