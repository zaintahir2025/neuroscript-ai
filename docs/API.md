# API Contract (Supabase Edge Function `ai-chat` + RPCs)

Date: 2026-12-31. Version 0.8.0. This replaces the earlier ASP.NET Core proxy API contract. The old proxy OpenAPI file was removed from `main` and is preserved in branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0`. That proxy is no longer part of the approved architecture (ADR-007).

## Base URL

`https://tzkcgkdfykhhwvenfemc.supabase.co/functions/v1/ai-chat`

## Authentication

- `Authorization: Bearer <Supabase session access token>` (required; signed-in users only).
- `apikey: <publishable key>` (required by the Supabase gateway).
- Gateway config: `verify_jwt: true` (`supabase/config.jsonc`). The function also calls `auth.getUser()` to reject missing or invalid sessions.

## Request

`POST` with `Content-Type: application/json`. Body at most 256 KB.

```json
{
  "messages": [
    { "role": "user", "content": "Explain photosynthesis from my notes." },
    { "role": "assistant", "content": "## Big picture ..." },
    { "role": "user", "content": "Give me flashcards." }
  ],
  "style": "Study-style instruction for the learner (optional, max 600 chars)",
  "language": "english",
  "clientVersion": "0.8.0"
}
```

| Field | Rules |
|---|---|
| `messages` | 1–12 turns; role `user` or `assistant`; content 1–6,000 chars each; total ≤ 48,000 chars; at least one `user` turn |
| `style` | Optional string, trimmed to 600 chars. The app sends the preset's study-style instruction, not the profile name or disability label |
| `language` | `english` (default), `roman_urdu`, or `urdu` |
| `clientVersion` | Optional metadata string |

## Success response (`200`)

```json
{ "reply": "## Big picture\n...", "provider": "Supabase Edge Function" }
```

## Error response

```json
{ "errorCode": "RATE_LIMITED", "message": "Cloud AI limit reached. Wait a few minutes or use the offline options." }
```

| HTTP | `errorCode` | Meaning |
|---|---|---|
| 400 | `INVALID_INPUT` | Malformed JSON or invalid messages |
| 400 | `CONTENT_BLOCKED` | Gemini safety block or prohibited-content finish reason |
| 400 | `INVALID_REQUEST` | Upstream rejected the request as invalid |
| 401 | `UNAUTHORIZED` | Missing/invalid session token |
| 404 | `NOT_FOUND` (gateway) | Function not deployed |
| 405 | `METHOD_NOT_ALLOWED` | Method other than POST/OPTIONS |
| 413 | `PAYLOAD_TOO_LARGE` | Body over 256 KB |
| 429 | `RATE_LIMITED` | Per-user limit reached (default 20 per 5 minutes) or Gemini rate limit; includes `Retry-After` |
| 502 | `UPSTREAM_AUTH` | Server Gemini key rejected |
| 502 | `MODEL_NOT_FOUND` | Configured model unavailable |
| 502 | `UPSTREAM_ERROR` | Gemini 5xx, network error, empty or unreadable reply |
| 503 | `AI_NOT_CONFIGURED` | `GEMINI_API_KEY` missing or model name invalid |
| 503 | `BACKEND_NOT_READY` | Rate-limit migration 0003 not applied or runtime not configured |
| 504 | `UPSTREAM_TIMEOUT` | Gemini timeout (45 s) or gateway timeout |

The app maps these codes to `AiFailureKind`, falls back to the on-device model or rule-based coach (except safety blocks, which never fall back), and shows a plain-language notice.

## Server secrets and settings

| Name | Required | Default | Purpose |
|---|---|---|---|
| `GEMINI_API_KEY` | Yes | none | Gemini API key (never sent to clients) |
| `GEMINI_MODEL` | No | `gemini-3.5-flash-lite` | Must match `^gemini-[a-zA-Z0-9.-]+$` |
| `AI_RATE_LIMIT` | No | `20` | Requests per user per 5-minute window |

Set on the hosted project with `supabase secrets set GEMINI_API_KEY=...` and deploy with `supabase functions deploy ai-chat`.

## Logging

Metadata only: event name, status, elapsed ms, turn count, reply length. Message text and keys are never logged.

## Database RPCs

| RPC | Caller | Purpose |
|---|---|---|
| `public.consume_ai_rate_limit(p_limit integer, p_window_seconds integer)` | `authenticated` (called by Edge Function with user JWT) | Returns `true` when the caller is under the limit; counts per `auth.uid()` in `public.ai_rate_limits` (no client grants, RLS enabled) |
| `public.delete_my_account()` | `authenticated` | Deletes the caller's auth user and cascades owned data; removes avatar objects (migration 0002) |

## Optional direct Gemini path (not the approved shared backend)

For eligible developer testing the app can call Gemini directly with a personal key stored in secure storage: `POST https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent` with `x-goog-api-key`. This path is user-supplied and optional. It is not used for shared student accounts.

## Status

Deployment and migrations 0002/0003 are **NOT DONE YET**. Live Edge Function tests are **NOT TESTED YET**. Local unit tests in `test/ai_chat_service_test.dart` use fake HTTP clients to verify the request shape and fallback behavior.
