# ASP.NET Core Proxy Gateway API Specification

This document describes the current REST endpoints exposed by the standalone NeuroScript AI proxy (`server/NeuroScriptProxy/`), built with ASP.NET Core (.NET 10). Configured builds call the proxy from transcript review or Saved scans after consent.

---

## 1. Overview & Authentication

The proxy gateway provides rate limiting and a stateless API. The default provider is mock. Setting `LESSON_PROVIDER=gemini`, `GEMINI_MODEL` and `GEMINI_API_KEY` in the server environment enables Gemini for lesson generation and tutor mode. See the README for setup.

* **Local URL:** The `http` launch profile uses `http://localhost:5255`; use the address printed by ASP.NET Core if running another profile. No production deployment URL is configured or verified.
* **OpenAPI Specification:** Planning contract at [`docs/contracts/proxy-api.openapi.yaml`](contracts/proxy-api.openapi.yaml). It includes a proposed operation not implemented in the current runtime; this page describes current routes.
* **Authentication Header:** All protected endpoints require an `X-Api-Key` HTTP header.
  * The server performs a constant-time cryptographic equality check (`CryptographicOperations.FixedTimeEquals`) against the configured server secret (`NEUROSCRIPT_PROXY_API_KEY`).
  * Empty or missing keys return `HTTP 401 Unauthorized`.
* **Client Identification Header:** Callers may supply `X-Install-Id`. The current service uses its value as an in-memory rate-limit key; if omitted it uses `anonymous-client`. Configured builds can call it from Saved scans.

---

## 2. Rate Limiting & Quotas

The proxy uses an in-memory sliding-window rate limiter:

* **Default Limit:** 20 requests per minute per `X-Install-Id`.
* **Standard Response Headers:**
  * `X-RateLimit-Limit`: Maximum requests permitted within the 1-minute window (e.g., `20`).
  * `X-RateLimit-Remaining`: Count of requests remaining in the current window.
  * `Retry-After`: Returned on `HTTP 429 Too Many Requests`, specifying seconds the client must wait before retrying.

---

## 3. Endpoints

### 3.1 Health Check (`GET /health`)

Returns the operational status of the proxy gateway and the active lesson generation provider.

* **Method:** `GET`
* **Path:** `/health`
* **Authentication:** None required (public health probe).

#### Response 200 OK

`timestamp` is generated at runtime; the value below is a placeholder.

```json
{
  "status": "Healthy",
  "timestamp": "<UTC date-time generated at runtime>",
  "provider": "Mock Generator (M3 Baseline)"
}
```

---

### 3.2 Lesson Generation (`POST /api/v1/lessons/generate`)

Returns a mock or Gemini lesson. Gemini responses use source "cloud". The server checks reference bounds and graph endpoints. When `mode` is `tutor`, the endpoint instead returns a tutor reply for the `tutor` object (actions `ask`, `hint` and `grade`); tutor mode is available only with the Gemini provider. Citation range checks do not prove semantic support. Factual accuracy is NOT MEASURED YET.

* **Method:** `POST`
* **Path:** `/api/v1/lessons/generate`
* **Headers:**
  * `Content-Type: application/json`
  * `X-Api-Key: <client-proxy-key>`
  * Optional `X-Install-Id: <installation-id>`; omitted IDs share the `anonymous-client` rate-limit key.
* **Payload Constraints:**
  * Maximum request body size: 256 KB (enforced at Kestrel web server level).
  * Maximum lines array count: 200 lines.
  * Maximum total characters: 25,000 characters.

#### Request Example

```json
{
  "noteHash": "36ee46c1ffe25295fa612eea57275be5c05f13fff87d58e803949599c150653c",
  "profile": "Dyslexia",
  "mode": "standard",
  "clientVersion": "0.3.1-m3",
  "lines": [
    "Photosynthesis",
    "Chloroplast: contains chlorophyll."
  ]
}
```

#### Response 200 OK

*Conforms strictly to [`docs/contracts/lesson.schema.json`](contracts/lesson.schema.json)*.

The mock provider returns a lesson-shaped response. Source-line references in mock data do not establish that content is accurate or grounded.

```json
{
  "schemaVersion": 1,
  "title": "Photosynthesis",
  "meta": {
    "profile": "Dyslexia",
    "source": "mock",
    "promptVersion": "v1"
  },
  "conceptMap": {
    "nodes": [
      { "id": "n1", "label": "Photosynthesis", "sourceLines": [1] },
      { "id": "n2", "label": "Chloroplast: contains chl...", "sourceLines": [2] }
    ],
    "edges": [
      { "from": "n1", "to": "n2", "label": "leads to" }
    ]
  },
  "flashcards": [
    {
      "id": "c1",
      "question": "Explain the concept from line 1: Photosynthesis",
      "answer": "Photosynthesis",
      "sourceLines": [1],
      "chunks": ["Explain the concept from line 1: Photosynthesis", "Photosynthesis"]
    },
    {
      "id": "c2",
      "question": "What is Chloroplast?",
      "answer": "contains chlorophyll.",
      "sourceLines": [2],
      "chunks": ["What is Chloroplast?", "contains chlorophyll."]
    }
  ],
  "rawNotes": "Photosynthesis\nChloroplast: contains chlorophyll.",
  "verificationQuestion": {
    "question": "Based on line 1, what is the main topic introduced?",
    "sourceLines": [1]
  }
}
```

---

## 4. Error Responses (`application/problem+json`)

Errors created by the endpoint use RFC 7807-style Problem Details objects. Oversized request bodies may be rejected by Kestrel before the endpoint runs, so their response body is not guaranteed to use this format.

```json
{
  "type": "about:blank",
  "title": "Rate Limit Exceeded",
  "status": 429,
  "detail": "Rate limit of 20 requests per minute exceeded. Retry after the interval shown in the Retry-After header.",
  "errorCode": "RATE_LIMITED"
}
```

### Error code reference

| Status Code | Error Code | Root Cause |
| :--- | :--- | :--- |
| **400 Bad Request** | `INVALID_INPUT` | Missing `noteHash` or empty `lines` array. |
| **401 Unauthorized** | `UNAUTHORIZED` | Missing or invalid `X-Api-Key` header. |
| **413 Payload Too Large** | `LINE_LIMIT_EXCEEDED` | Request contains more than 200 lines. |
| **413 Payload Too Large** | `CHAR_LIMIT_EXCEEDED` | Cumulative text exceeds 25,000 characters. |
| **429 Too Many Requests** | `RATE_LIMITED` | Install ID exceeded 20 requests in 60 seconds. |
| **502 Bad Gateway** | `UPSTREAM_ERROR` | The configured lesson provider failed. |
| **503 Service Unavailable** | `PROXY_NOT_CONFIGURED` | Server missing `NEUROSCRIPT_PROXY_API_KEY` configuration. |
| **503 Service Unavailable** | `TUTOR_UNAVAILABLE` | Tutor mode was requested while the mock provider is active. |

---

## 5. Security and privacy boundary

1. **Current service behavior:**
   * The proxy implementation has no database or file-based request-content store. Request content is passed to the provider in memory; the selected provider can be Gemini. This code review does not establish behavior of a future deployment or hosting environment.
2. **Logging:**
   * Success and rate-limit log messages include metadata such as a masked install ID, profile, line/character counts, status, and elapsed time. The error handler also logs exception diagnostics and profile. The endpoint code does not deliberately log transcript or card text.
3. **Mock provider scope:**
   * In Gemini mode, Google receives numbered transcript lines and style instructions derived from the preset. Photos, the installation ID, hash and profile label are excluded from the provider payload.
