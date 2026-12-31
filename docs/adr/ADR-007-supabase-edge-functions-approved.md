# ADR-007: Supabase Edge Functions as the approved cloud backend

Status: Accepted by the FYP supervisor (2026-12-31). Supersedes the ASP.NET Core proxy part of ADR-006.

## Context

The original proposal and midterm plan used a separate ASP.NET Core (.NET 10) proxy hosted outside the app, with Microsoft Azure named as a possible host. In practice a separately hosted proxy adds another service to deploy, pay for, secure and explain, while the app already uses Supabase for Auth, Postgres and Storage.

The FYP supervisor has officially approved migrating the cloud backend from ASP.NET Core to **Supabase Edge Functions**. Microsoft Azure and separately hosted ASP.NET Core services are no longer required.

## Decision

- The managed cloud AI endpoint becomes one Supabase Edge Function: `supabase/functions/ai-chat/index.ts` (Deno TypeScript), served at `https://tzkcgkdfykhhwvenfemc.supabase.co/functions/v1/ai-chat`.
- The function requires a valid signed-in Supabase user session (`Authorization: Bearer <access token>`). Guests do not call it; guests use the on-device model or the rule-based coach, or may use the optional personal Gemini key path.
- Inputs: JSON only, at most 12 turns, at most 6,000 characters per turn, at most 48,000 characters in total, body at most 256 KB. The app sends a study-style instruction (`style`) and reply language code (`language`), never the profile name or any disability label.
- Rate limiting is durable per user in Postgres through `public.consume_ai_rate_limit()` (migration `0003_ai_rate_limit_and_grants.sql`), default 20 requests per 5 minutes.
- `GEMINI_API_KEY` is stored as a Supabase function secret. No secret is compiled into the app. The publishable key remains the only Supabase key in the app.
- Errors use stable codes: `UNAUTHORIZED`, `INVALID_INPUT`, `PAYLOAD_TOO_LARGE`, `RATE_LIMITED`, `CONTENT_BLOCKED`, `INVALID_REQUEST`, `UPSTREAM_AUTH`, `MODEL_NOT_FOUND`, `UPSTREAM_TIMEOUT`, `UPSTREAM_ERROR`, `AI_NOT_CONFIGURED`, `BACKEND_NOT_READY`.
- Logs contain metadata only (event, status, elapsed time, turn count, reply length). Message text is never logged.
- The app keeps the optional personal Gemini key path for eligible developer testing, and the full fallback chain: Edge Function → personal Gemini (if configured) → on-device Qwen3 0.6B (English only) → deterministic OfflineStudyCoach.
- The original proposal PDF, midterm execution plan and ASP.NET Core source are not edited. The proposal PDF and midterm plan stay in place. The ASP.NET Core source is preserved in Git history at branch `archive/aspnet-core` and tag `archive-aspnet-core-0.7.0` (commit `e425560`), and is removed from the active `main` tree.
- `.github/workflows/deploy-proxy.yml`, `tool/smoke-azure.ps1`, `tool/run-online.ps1` and the .NET steps of `ci.yml` are removed from `main`. CI now type-checks the Edge Function with Deno.

## Consequences

- One cloud platform (Supabase) covers Auth, Postgres, Storage and cloud AI. No Azure subscription and no separate proxy host are needed.
- The free Supabase plan and Gemini free tier set practical limits; the per-user rate limit and fallback chain protect the app from quota exhaustion.
- `supabase login`, `supabase db push` (migrations 0001–0003), `supabase secrets set GEMINI_API_KEY=...` and `supabase functions deploy ai-chat` are still required by the project owner. These were **NOT DONE** by the build agent (no Supabase access token) and the deployed function is **NOT TESTED YET** against live Supabase and Gemini.
- Earlier backend test results (94 .NET tests, 93 passed, 1 skipped) are historical and belong to the archived branch/tag, not to the active 0.8.0 tree.
