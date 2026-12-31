# NeuroScript AI 0.8.0

Supervisor-approved migration to Supabase Edge Functions as the final cloud backend (ADR-007). The ASP.NET Core source is preserved in Git at branch `archive/aspnet-core` and tag `archive-aspnet-core-0.7.0` (commit `e425560`). Microsoft Azure and separately hosted ASP.NET Core services are no longer required.

## Highlights

- Study Library (notes, search, PDF/photo import with on-device OCR) and interactive study tools (flashcards, quiz, mind map) parsed from assistant replies.
- Home, AI Chat, Study Library and Profile navigation; navigation stays visible at 200% text size.
- Supabase Auth wiring (sign in, sign up, password reset, email change, sign out, guest), Profile/Edit Profile, owner-scoped local data, full account deletion via `delete_my_account()` RPC.
- Cloud sync: profile, preferences, notes, study sets, chats and messages. Pull before push, `updated_at` last-write-wins.
- Cloud AI backend: Supabase Edge Function `ai-chat` (Deno TypeScript) for signed-in users with session JWT, input limits, durable per-user rate limit (migration 0003), server-side Gemini key and stable error codes. Optional personal Gemini key path kept for eligible testing. On-device Qwen3 0.6B (English) and rule-based coach remain as fallbacks.
- Migration 0002 (study_sets, stricter chat_messages RLS, revoked anon grants, size checks, delete_my_account) and migration 0003 (ai_rate_limits, consume_ai_rate_limit).
- Docs updated: architecture, tech stack, API, deployment, privacy/security, diagrams, ADR-006/ADR-007 and requirement traceability.

## Verification

- `dart format lib test`: 0 changed.
- `flutter analyze --no-pub`: No issues found.
- `flutter test --no-pub`: 54 passed, 0 failed.
- Release APK: 66,710,961 bytes, version 0.8.0 (version code 8000), package `ai.neuroscript.app`.
- SHA-256: `65397efdd15dde726759b41fe6566f79fe752471fe773c0d06c881e61aa2e832`
- APK carries the Supabase Edge Function URL (`/functions/v1/ai-chat`) and no old proxy path or secret-key patterns.
- APK is debug-signed (no production keystore available).

## Not done yet

- Hosted Supabase migrations 0002/0003 and Edge Function deployment (`supabase login`, `supabase db push`, `supabase secrets set GEMINI_API_KEY=...`, `supabase functions deploy ai-chat`).
- Live Edge AI, rate-limit, auth, RLS, sync and account deletion tests.
- Deno local type check; physical-device install/OCR/TTS/Qwen tests; iOS build.

This release is marked pre-release while hosted deployment and live tests remain pending.
