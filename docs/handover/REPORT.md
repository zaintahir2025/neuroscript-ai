# NeuroScript AI 0.8.0 — Handover Note

Date: 2026-12-31. This note replaces the stale build-4023 handover content. Older handover artifacts (poster, slides, demo video, usability templates) are historical records of earlier milestones and do not describe version 0.8.0.

## Scope and user control

Learners choose study preferences and reading, attention and communication settings. Profiles are optional presentation presets, not diagnoses. Cloud AI, accounts and sync are opt-in. Student outcomes are NOT MEASURED YET.

## Current delivery

- Version 0.8.0 (version code 8000), package `ai.neuroscript.app`, single Android APK at `apk/NeuroScript.apk` and in the GitHub Release `v0.8.0`.
- Flutter client with Home, AI Chat, Study Library and Profile; notes, interactive flashcards/quiz/mind map; encrypted Drift storage; optional Supabase Auth/sync; full account deletion through `delete_my_account()` RPC.
- Approved cloud AI backend: Supabase Edge Function `ai-chat` (`supabase/functions/ai-chat/index.ts`) for signed-in users, with server-side `GEMINI_API_KEY`, input limits and durable per-user rate limiting (migration 0003). Optional personal Gemini key path remains for eligible testing. On-device Qwen3 0.6B (English) and the rule-based coach are the offline fallbacks.
- Supervisor-approved architecture change from ASP.NET Core to Supabase Edge Functions is recorded in `docs/adr/ADR-007-supabase-edge-functions-approved.md`. Microsoft Azure and a separately hosted ASP.NET Core service are no longer required. The original ASP.NET Core source is preserved in Git at branch `archive/aspnet-core` and tag `archive-aspnet-core-0.7.0` (commit `e425560`). The original proposal PDF and midterm plan are unchanged.

## Deployment still required by the project owner

1. `supabase login`
2. `supabase link --project-ref tzkcgkdfykhhwvenfemc`
3. `supabase db push` (migrations 0001–0003)
4. `supabase secrets set GEMINI_API_KEY=<key> GEMINI_MODEL=gemini-3.5-flash-lite AI_RATE_LIMIT=20`
5. `supabase functions deploy ai-chat`

These steps were NOT DONE by the build agent (no Supabase access token). Until they are done, live Edge AI and in-app account deletion will report a clear setup error.

## Reproducible checks

- `dart format lib test`
- `flutter analyze --no-pub`
- `flutter test --no-pub` (54 passed)
- `deno check supabase/functions/ai-chat/index.ts` (CI; not run locally because Deno is not installed)
- `flutter build apk --release --no-pub`
- Evidence: `docs/evidence/20261231-final-review-0.8.0.txt` and earlier dated logs.

## Verification limits

- Physical Android: APK install, live auth/sync, account deletion, Edge AI request/rate limit, in-app Qwen download/inference, camera OCR, TTS/STT, keystore and screen-reader checks are NOT TESTED YET.
- iOS build and device checks: NOT TESTED (Windows host).
- Production signing keystore unavailable; APK is debug-signed for in-place update compatibility.
- Hosted RLS/cross-account tests and Deno local type check: NOT DONE.
- Student evaluation, accessibility conformance, performance benchmarks and learning outcomes: NOT MEASURED YET.

## Evidence limits

Earlier build 4023/4014/4015 logs and reports describe older architecture (bundled models, ASP.NET proxy, direct embedded Gemini key). They are kept in `docs/evidence/` and the archived branch only as history and must not be cited as 0.8.0 results.
