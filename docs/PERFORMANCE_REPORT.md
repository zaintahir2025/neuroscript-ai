# Performance Report — Local Mock Load Test (historical, archived ASP.NET Core service)

Date: 2026-12-31. **Historical only.** This load test was run against the earlier ASP.NET Core proxy `server/NeuroScriptProxy` (now archived at branch `archive/aspnet-core`, tag `archive-aspnet-core-0.7.0`). It does not describe the approved Supabase Edge Function `ai-chat`, and Edge Function latency, Gemini latency, mobile latency and production networking for 0.8.0 are **NOT MEASURED YET**.

## 1. Setup

- Server: `dotnet run --project server/NeuroScriptProxy --configuration Release --no-build --no-launch-profile --urls http://127.0.0.1:5255`
- Environment: `NEUROSCRIPT_PROXY_API_KEY=perf-key`, `GLOBAL_RATE_LIMIT=100000`, `LESSON_PROVIDER=mock`, `ASPNETCORE_ENVIRONMENT=Development`
- Host: Windows (`OS Version 10.0.26200`), .NET SDK 10.0.405, Node v26.7.0
- Client: Node `fetch` loopback script (`build/load-test.mjs`), 10 warm-up requests, then 100 requests per concurrency level
- Endpoint: `POST /api/v1/chat` with a one-message synthetic payload and a unique `X-Install-Id` per request. Unique IDs and raised network limit avoid measuring 429 responses; this is a processing benchmark, not a rate-limit test.
- Raw results: `build/perf-results.json`

## 2. Measured results

| Concurrency | Requests | Error rate | Throughput (req/s) | Avg (ms) | P50 (ms) | P95 (ms) | P99 (ms) |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 100 | 0% | 196.2 | 5.05 | 4.62 | 8.41 | 13.09 |
| 10 | 100 | 0% | 286.5 | 33.99 | 33.69 | 50.49 | 52.67 |
| 25 | 100 | 0% | 311.7 | 75.35 | 79.31 | 103.69 | 106.20 |
| 50 | 100 | 0% | 342.5 | 133.99 | 134.31 | 196.99 | 200.41 |
| 100 | 100 | 0% | 463.6 | 147.74 | 149.78 | 158.77 | 170.21 |

## 3. Interpretation and limits

- With the mock provider, all requests succeeded and no errors occurred at up to 100 concurrent client connections.
- Latency rises with concurrency. The Node loopback client and fixed request count (100) affect the numbers; at concurrency 100 there is only about one request per worker, so this is a short burst, not a steady-state saturation test.
- CPU and memory usage of the server process were **NOT MEASURED**.
- No external AI provider was called. Gemini latency and quota behavior are **NOT MEASURED** here.
- Results apply only to this host and this run. They are not a production capacity guarantee.

## 4. Optimization notes

- The mock path is CPU-cheap; request time is dominated by JSON handling and middleware at higher concurrency.
- The server is stateless and uses a shared `HttpClient` handler for Gemini calls, with connection pooling (`PooledConnectionLifetime = 5 min`).
- Streaming responses are not implemented; chat/lesson responses are buffered JSON. This is acceptable for current payload limits.
