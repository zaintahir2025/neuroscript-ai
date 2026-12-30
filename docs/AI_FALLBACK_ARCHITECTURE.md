# AI Provider and Fallback Architecture

## 1. Routing policy

The Flutter app owns the reply chain. The backend is only one online path.

1. **Gemini online:** If the build has a direct Gemini key (`GEMINI_API_KEY`), Flutter calls Gemini directly with a 50 s timeout. Otherwise, if `PROXY_URL` and `API_KEY` are configured, Flutter calls the .NET proxy `POST /api/v1/chat` (55 s client timeout); the proxy calls Gemini using the server-side `GEMINI_API_KEY` and a 50 s upstream deadline.
2. **On-device Qwen3 0.6B (English only):** If online configuration is absent, the request fails, or the online call times out, English messages try the local model with a 4-minute timeout. The model must already be downloaded (or the first download must succeed) and the device memory/storage gate must pass. Qwen is not used for Roman Urdu or Urdu.
3. **Rule-based `OfflineStudyCoach`:** If the local model is unavailable, fails, times out or is skipped (non-English), the coach answers. It never calls the network.

The reply source is shown to the user: `gemini`, `proxy`, `local` or `offline`.

The server never invokes Qwen and never mediates offline inference. Ollama is not introduced. The first local-model download needs internet; after download, on-device inference is independent of the backend and internet. If the model is not present and the phone is offline, the coach still answers.

```mermaid
flowchart TD
    U[Student sends message] --> L{Language?}
    L -->|Roman Urdu / Urdu| Coach[OfflineStudyCoach: source offline]
    L -->|English| Online{Online AI configured?}
    Online -->|Direct Gemini key| G[Gemini direct]
    Online -->|Proxy URL + API key| P[.NET proxy /api/v1/chat]
    P --> PG[Gemini provider]
    Online -->|None| Local
    G -->|OK| OK1[Reply source gemini]
    PG -->|OK| OK2[Reply source proxy]
    G -->|Fail / timeout / 429| Local
    PG -->|Fail / timeout / 429| Local
    Local[Try LocalLlm Qwen3 0.6B] -->|OK| OK3[Reply source local]
    Local -->|Unavailable / fail / timeout| Coach
    Coach --> OK4[Reply source offline]
```

## 2. Backend provider management

- `ILessonGenerator` and `IChatGenerator` decouple endpoints from providers.
- `LESSON_PROVIDER=mock` registers deterministic mock lesson/chat services. This is the default and is used in tests and load tests.
- `LESSON_PROVIDER=gemini` registers `GeminiLessonGenerator` and `GeminiChatService` with a shared typed `HttpClient` (`AllowAutoRedirect=false`, 8 s connect timeout, 5 min pooled connection lifetime, infinite client timeout because each generator owns its deadline).
- Startup fails fast when Gemini mode has a missing/matching proxy key, missing Gemini key, or invalid model name.
- Mock lesson responses set `meta.source = "mock"`. Gemini lesson responses set `meta.source = "cloud"`. Mock chat responses use provider `"Mock"`; Gemini chat uses `"Gemini"`. Mock responses do not claim to be AI.

## 3. Failure handling

| Condition | Backend behavior | Client behavior |
|---|---|---|
| Gemini 200 valid | Return normalized reply/lesson. | Show source `gemini` or `proxy`. |
| Gemini 429 | Parse `Retry-After` (seconds or HTTP date); return `429 RATE_LIMITED`. | Falls back to local model/coach; does not retry in a loop. |
| Gemini 503 | Map to `503 RATE_LIMITED` with 20 s Retry-After. | Falls back. |
| Gemini 5xx/other non-success | Map to `502 UPSTREAM_ERROR` with generic detail. | Falls back. |
| Gemini timeout/deadline | Map to `504 UPSTREAM_TIMEOUT` (lesson/chat endpoint). | Falls back. |
| Malformed/empty Gemini response | Safe `UPSTREAM_ERROR`; no stack trace. | Falls back. |
| Safety/recitation block | `400 CONTENT_BLOCKED` for lesson/tutor; chat maps safety finish reasons to `400 CONTENT_BLOCKED`. | Shows safe error or coach fallback depending on path. |
| Client disconnects | Cancellation propagates; endpoint logs and returns 499 when it can respond. | No duplicate generation inside backend. |
| Proxy key missing | 503 `PROXY_NOT_CONFIGURED` (Production refuses to start). | Falls back. |
| Proxy unreachable | No backend call completes; Flutter catches and falls back. | Local Qwen/coach works without backend. |
| Local model missing/corrupt | Backend not involved. | `LocalLlm` throws; coach answers. |
| Local memory/storage too low | Backend not involved. | `LocalLlm` throws; coach answers. |
| All paths fail | Backend not involved. | Coach returns controlled reply; app does not crash. |

## 4. Retry and cancellation policy

- Lesson generator: retries only before HTTP delivery — one retry for DNS/TLS failures, up to three attempts for isolated connect timeout; never retries after a response may have consumed quota.
- Chat service uses the same pre-delivery retry rules. Timeout deadline is 50 s.
- Both expose cancellation tokens; request cancellation stops work and is not reported as an upstream failure.
- No unbounded retry loops or fallback cycles exist.

## 5. Verification status

- Backend unit/integration tests (2026-12-31, 0.6.0): 89 passed, 1 skipped (live Gemini), 0 failed. Failure simulation covers 429, 503, 500, 400 upstream, malformed JSON, empty candidates, safety block, timeouts, generic errors, rate limits, auth failures, oversized/malformed payloads, cancellation in mock chat, retries, concurrency.
- Live Gemini calls: **NOT TESTED** in this run (live test skipped; no credentials used).
- Flutter tests: 34 passed; they use mock HTTP clients and do not prove physical-device behavior.
- Emulator offline check (0.6.0, emulator-5554, network disabled): app completed onboarding and the chat screen showed "On-device coach is ready."; a typed question returned the rule-based coach reply labelled "On-device coach". See `docs/evidence/20261231-final-release.txt`.
- Current in-app 397 MB Qwen download and on-device Qwen inference: **NOT TESTED YET** end-to-end on a suitable device. Earlier bundled-model emulator checks are historical (`docs/evidence/20261229-emulator-qwen.txt`).
