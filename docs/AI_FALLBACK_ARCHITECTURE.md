# AI Provider and Fallback Architecture

Date: 2026-12-31. Version 0.8.0. Approved cloud backend: Supabase Edge Functions (ADR-007).

## 1. Routing policy

The Flutter app owns the reply chain. The approved shared backend is one signed-in cloud path.

1. **Supabase Edge Function `ai-chat` (signed-in users):** If the learner has a Supabase session and cloud consent is on and offline-only is off, Flutter calls `POST /functions/v1/ai-chat` with the session access token (55 s client timeout). The function verifies the JWT, checks input limits, consumes the per-user rate limit, calls Gemini with the server-side `GEMINI_API_KEY` (45 s upstream timeout) and returns a reply or a stable error code.
2. **Direct Gemini (optional, personal key):** If no Edge Function path is active (guest or signed in without session) and the learner saved a personal Gemini key in secure storage, Flutter calls Gemini directly (45 s timeout) after consent.
3. **On-device Qwen3 0.6B (English only):** If no online path is configured, or the online call fails/times out, English messages try the local model with a 4-minute timeout. The model must be downloaded and verified and the device memory/storage gate must pass. Qwen is not used for Roman Urdu or Urdu.
4. **Rule-based `OfflineStudyCoach`:** If the local model is unavailable, fails, times out or is skipped (non-English), the coach answers. It never calls the network.

Safety blocks return a safety notice and never fall back.

The reply source is shown to the user: `edge` (Supabase Edge Function), `gemini`, `local` or `offline`. Older stored chats may still show the legacy `proxy` label.

The server never invokes Qwen and never mediates offline inference. Ollama is not introduced. The first local-model download needs internet; after download, on-device inference is independent of the backend and internet. If the model is not present and the phone is offline, the coach still answers.

```mermaid
flowchart TD
    U[Student sends message] --> L{Language?}
    L -->|Roman Urdu / Urdu| Coach[OfflineStudyCoach: source offline]
    L -->|English| Online{Online AI allowed?}
    Online -->|Signed-in session| E[Supabase Edge Function ai-chat]
    E --> EG[Gemini provider with server key]
    Online -->|No session, personal key| G[Gemini direct]
    Online -->|None| Local
    E -->|OK| OK1[Reply source edge]
    G -->|OK| OK2[Reply source gemini]
    E -->|Fail / timeout / 429 / 5xx| Local
    G -->|Fail / timeout / 429| Local
    Local[Try LocalLlm Qwen3 0.6B] -->|OK| OK3[Reply source local]
    Local -->|Unavailable / fail / timeout| Coach
    Coach --> OK4[Reply source offline]
```

## 2. Edge Function behavior

- Runtime: Deno TypeScript in `supabase/functions/ai-chat/index.ts`. `verify_jwt: true` in `supabase/config.jsonc`, plus an explicit `auth.getUser()` check.
- Inputs: JSON only; 1–12 turns; 1–6,000 chars per turn; ≤ 48,000 chars total; body ≤ 256 KB. The app sends a study-style instruction and language code, never disability labels.
- Rate limit: `public.consume_ai_rate_limit()` (migration 0003), default 20 requests per 5 minutes per user.
- Errors: stable `errorCode` values (`UNAUTHORIZED`, `INVALID_INPUT`, `PAYLOAD_TOO_LARGE`, `RATE_LIMITED`, `CONTENT_BLOCKED`, `INVALID_REQUEST`, `UPSTREAM_AUTH`, `MODEL_NOT_FOUND`, `UPSTREAM_TIMEOUT`, `UPSTREAM_ERROR`, `AI_NOT_CONFIGURED`, `BACKEND_NOT_READY`). The app maps these to `AiFailureKind` (retry, cooldown, no retry).
- Logs: metadata only (event, status, elapsed ms, turn count, reply length). No message text or keys.
- Retries: transient network/DNS/TLS errors before a response are retried with backoff and jitter; 429, 5xx, timeouts, auth and model errors follow the circuit breaker and `Retry-After`.

## 3. Failure handling

| Condition | Edge Function behavior | Client behavior |
|---|---|---|
| Gemini 200 valid | Return `{reply, provider}`. | Show source `edge`. |
| Gemini 429 | Return `429 RATE_LIMITED` with `Retry-After`. | Falls back to local model/coach; no retry loop. |
| User limit reached | Return `429 RATE_LIMITED` with `Retry-After: 60`. | Falls back. |
| Gemini 503 | Return `502 UPSTREAM_ERROR` with `Retry-After`. | Falls back. |
| Gemini 5xx/other non-success | Return generic `502 UPSTREAM_ERROR`. | Falls back. |
| Gemini timeout | Return `504 UPSTREAM_TIMEOUT`. | Falls back. |
| Malformed/empty Gemini response | Return safe `UPSTREAM_ERROR`. | Falls back. |
| Safety/recitation block | Return `400 CONTENT_BLOCKED`. | Shows safety notice, never falls back. |
| Missing/expired JWT | Return `401 UNAUTHORIZED`. | Falls back. |
| Server secret missing/model invalid | Return `503 AI_NOT_CONFIGURED`. | Falls back. |
| Migration 0003 not applied | Return `503 BACKEND_NOT_READY`. | Falls back. |
| Function unreachable | No reply. | Flutter catches and falls back. |
| Local model missing/corrupt | Backend not involved. | `LocalLlm` throws; coach answers. |
| Local memory/storage too low | Backend not involved. | `LocalLlm` throws; coach answers. |
| All paths fail | Backend not involved. | Coach returns controlled reply; app does not crash. |

## 4. Verification status

- Flutter tests (`flutter test --no-pub`, 2026-12-31): 54 passed, 0 failed. They use fake HTTP clients and do not prove physical-device or live-network behavior.
- Live Edge Function deployment, live Gemini call through the Edge Function, and rate-limit behavior: **NOT TESTED YET**.
- Local Deno type check: NOT RUN locally (Deno not installed on the build host); CI step added (`deno check supabase/functions/ai-chat/index.ts`).
- Earlier .NET proxy tests (93 passed, 1 skipped) are historical and belong to branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0`.
- Device Qwen download/inference, OCR, TTS/STT: **NOT TESTED YET** on a physical device.
