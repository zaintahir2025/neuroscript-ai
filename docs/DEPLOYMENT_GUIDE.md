# Deployment Guide — NeuroScript AI Proxy

## 1. Prerequisites

- .NET 10 SDK/runtime (project targets `net10.0`).
- A server-side secret for `NEUROSCRIPT_PROXY_API_KEY`.
- For Gemini mode: a separate `GEMINI_API_KEY` and a model name matching `gemini-[a-zA-Z0-9.-]+`.
- HTTPS termination (reverse proxy, Azure App Service or similar) for production. HSTS and HTTPS redirection are enabled when `ASPNETCORE_ENVIRONMENT=Production`.

## 2. Local run (mock provider)

```bash
NEUROSCRIPT_PROXY_API_KEY=local-dev-key LESSON_PROVIDER=mock \
  dotnet run --project server/NeuroScriptProxy --urls http://127.0.0.1:5255
```

Health check: `curl http://127.0.0.1:5255/health`.

On Windows, `server/run-gemini.ps1` reads `GEMINI_API_KEY`, `GEMINI_MODEL` and `NEUROSCRIPT_PROXY_API_KEY` from `server/.env` in a child process and runs the proxy in Gemini mode. `-TestLive` runs the optional live test. `server/.env` is ignored by Git; never commit it.

## 3. Environment variables and configuration

| Variable | Required | Purpose |
|---|---|---|
| `NEUROSCRIPT_PROXY_API_KEY` | Yes in Production | Shared client key checked on every `/api/v1/*` request. Startup fails in Production if missing. |
| `LESSON_PROVIDER` | No (default `mock`) | `mock` or `gemini`. |
| `GEMINI_API_KEY` | Gemini mode | Server-side Gemini key. Must not equal the proxy key. |
| `GEMINI_MODEL` | Gemini mode | Gemini model name, for example a `gemini-...` model. |
| `GLOBAL_RATE_LIMIT` | No (default 120) | Per-IP requests per minute. |
| `AllowedOrigins` | No | CORS allow-list in `appsettings.json`; do not add `*` for credentialed browser calls. |

Never embed `GEMINI_API_KEY` in a distributed Flutter release build if the proxy path can be used. Direct Gemini builds embed a build-time key in the client and should be treated as private builds.

## 4. Build and test before deploy

```bash
dotnet restore server/NeuroScriptProxy/NeuroScriptProxy.sln
dotnet build server/NeuroScriptProxy/NeuroScriptProxy.sln --configuration Release
dotnet test server/NeuroScriptProxy/NeuroScriptProxy.sln --configuration Release --collect:"XPlat Code Coverage"
dotnet list server/NeuroScriptProxy/NeuroScriptProxy.sln package --vulnerable --include-transitive
```

CI (`.github/workflows/ci.yml`) runs Flutter checks, backend tests with coverage upload, and the NuGet vulnerability check. The existing `deploy-proxy.yml` workflow is manual (`workflow_dispatch`), requires Azure/OIDC secrets, and was **not executed** here.

## 5. Production considerations

- **Stateless service:** no database migration is needed for the backend.
- **Rate limits are per instance:** if you run more than one instance, replace the in-memory limiters with a shared store (for example Redis) or enforce limits at the edge.
- **Health probes:** use `/health/live` and `/health/ready`.
- **Logs:** audit logs are metadata-only. Ensure log retention and access controls match your privacy policy.
- **CORS:** update `AllowedOrigins` to the real frontend origins.
- **Request timeouts:** platform/proxy timeouts should allow the 60 s ASP.NET request timeout and the 45–50 s upstream deadlines.
- **No Dockerfile** exists in this repository; containerization would be a new deployment artifact. Azure App Service deployment is the only configured target.
- **Rollback:** redeploy the previous build artifact; there is no server-side schema or persistent state to roll back. Client compatibility is preserved for the documented `/health` and `/api/v1` contracts.

## 6. Verification status

- Local build/test/coverage/load test: verified (see `TESTING_REPORT.md`, `PERFORMANCE_REPORT.md`).
- Real Azure deployment, domain/TLS, secrets rotation, production Gemini quota: **NOT TESTED**.
- Multi-instance behavior: **NOT TESTED** and known to need shared rate-limit state.
