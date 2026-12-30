# ASP.NET Core Proxy API

Base URL in the local HTTP profile: `http://localhost:5255`. No production deployment URL is configured or verified in this repository. The proxy is optional. A public app build with no proxy URL and key runs fully on-device.

## Authentication and common headers

- `X-Api-Key: <key>` is required on all `/api/v1/*` routes. The server compares it with `NEUROSCRIPT_PROXY_API_KEY` in constant time.
- `X-Install-Id` is optional for per-install rate limiting. Missing values become `anonymous-client`; values over 128 characters are hashed for limiter storage.
- `X-Correlation-ID` is optional (1–64 characters of `A-Z a-z 0-9 . _ -`). The server returns a correlation ID on every response.
- Request bodies are JSON, maximum 256 KB.
- Limits: 20 requests/minute per install ID and 120 requests/minute per client IP by default (`GLOBAL_RATE_LIMIT` changes the network limit). `Retry-After` is returned on 429.
- Every response sends `Cache-Control: no-store`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer` and a restrictive `Permissions-Policy`.

## Endpoints

### `GET /health`, `GET /health/live`, `GET /health/ready`

Public. Returns `200` with `{ "status": "Healthy", "timestamp": "...", "provider": "..." }`. `provider` is the active lesson generator name (`Mock` or `Gemini`).

### `POST /api/v1/lessons/generate`

Headers: `X-Api-Key`, optional `X-Install-Id`.

Request fields: `noteHash` (non-blank), `lines` (1–200 non-blank strings, total at most 25,000 characters), `profile`, `mode` (`standard` or `tutor`), `clientVersion`. Optional `tutor` object for `mode: tutor` (`action: ask | grade | hint`, `style`, `language`, question/history limits). Tutor mode requires Gemini; the mock returns `503 TUTOR_UNAVAILABLE`.

Success returns the lesson JSON shape in `docs/contracts/lesson.schema.json` (or `TutorReply` for tutor mode). Gemini output is checked for schema, ID uniqueness, node/card count, citation line bounds, graph endpoints, and a conservative lexical source-support check: each node label and flashcard question+answer must share at least one content word (3+ letters/digits, not a stop word) with the lines it cites. This is not semantic grounding; accuracy is NOT MEASURED YET.

### `POST /api/v1/chat`

Headers: `X-Api-Key`, optional `X-Install-Id`.

Request:
```json
{
  "messages": [{ "role": "user", "content": "Cell: basic unit of life." }],
  "profile": "General",
  "language": "English",
  "clientVersion": "0.6.0"
}
```

Limits: 1–40 messages; roles `user` or `assistant`; each content up to 16,000 characters; total up to 60,000; language empty or `English | Roman Urdu | Urdu`.

Success:
```json
{ "reply": "## Big picture\n...", "provider": "Gemini" }
```

Mock mode returns a deterministic breakdown with provider `"Mock"`. Gemini mode sends a study-coach system prompt with the profile's style instruction. The profile category name (for example ADHD) is not sent in the prompt; the returned client label is still `proxy`. Gemini calls use temperature 0.3, max 4096 output tokens and a 50-second deadline.

## Error format

Errors use `application/problem+json`:
```json
{ "type": "about:blank", "title": "Rate Limit Exceeded", "status": 429, "detail": "...", "errorCode": "RATE_LIMITED" }
```

| Status | Error code | Cause |
|---|---|---|
| 400 | `INVALID_INPUT` | Invalid or missing fields, malformed JSON, invalid tutor payload |
| 400 | `CONTENT_BLOCKED` | Gemini safety or recitation block |
| 401 | `UNAUTHORIZED` | Missing or wrong `X-Api-Key` |
| 413 | `PAYLOAD_TOO_LARGE` | Body over 256 KB |
| 413 | `LINE_LIMIT_EXCEEDED` | More than 200 lesson lines |
| 413 | `CHAR_LIMIT_EXCEEDED` | More than 25,000 lesson characters |
| 429 | `RATE_LIMITED` | Install/network limit or upstream Gemini 429/503 |
| 499 | — | Client cancelled the request |
| 500 | `INTERNAL_ERROR` | Unhandled server error |
| 502 | `UPSTREAM_ERROR` | Provider failure, invalid/empty response or unexpected endpoint error |
| 503 | `PROXY_NOT_CONFIGURED` | Server is missing its proxy key |
| 503 | `TUTOR_UNAVAILABLE` | Tutor mode used with the mock provider |
| 504 | `UPSTREAM_TIMEOUT` | Upstream deadline expired |

## Security boundary

The proxy is stateless and has no database or request-content log. Audit logs contain metadata only (masked install ID, profile label, counts, status, elapsed time). The server keeps Gemini credentials in server environment variables. The proxy API key is a shared client secret, not user authentication. Rate limits are in-memory and do not coordinate across multiple server instances (NOT TESTED for multi-instance use). Live Gemini and a deployed proxy are NOT TESTED in the latest run.
