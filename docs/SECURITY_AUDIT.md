# Security Audit — 0.8.0

Date: 2026-12-31. Scope: repository source, current Git history patterns, dependencies, Supabase migrations/Edge Function and the built `apk/NeuroScript.apk`. Approved cloud backend: Supabase (ADR-007). Earlier 0.6.0 audit details are historical.

## Checks performed

| Check | Result |
|---|---|
| Current source secret pattern scan (`AIza...`, `ghp_...`, `github_pat_...`, private key blocks, `service_role`) | No matches outside excluded build dirs/APKs; Supabase publishable key only in `lib/core/app_config.dart` |
| APK extraction scan (all entries) for the same patterns | No secret patterns; see `docs/evidence/20261231-final-review-0.8.0.txt` |
| APK entries for `.env`, keystore, `.gguf`, `.onnx`, nested APK | None found |
| `apksigner verify --print-certs` | Recorded in `docs/evidence/20261231-final-review-0.8.0.txt` |
| Build defines | Release APK built with no `GEMINI_API_KEY`, `API_KEY`, `PROXY_URL` or Supabase secret define |
| Tracked keystores/env files | None; `.gitignore` excludes `.env*`, `*.jks`, `*.keystore`, `key.properties`, `*.apk`, models and build dirs |
| TLS/cleartext config | No cleartext traffic exception or TLS bypass; cloud calls use HTTPS (`tzkcgkdfykhhwvenfemc.supabase.co`, `generativelanguage.googleapis.com`) |
| Edge Function source | `supabase/functions/ai-chat/index.ts`: JWT check, input limits, per-user rate limit, server-side `GEMINI_API_KEY`, metadata-only logs; `verify_jwt: true` in `supabase/config.jsonc` |
| Migrations | 0002: RLS hardening, revoke anon grants, size checks, `delete_my_account()`. 0003: `ai_rate_limits` (RLS enabled, no client grants), `consume_ai_rate_limit()` granted to `authenticated` only |
| Git history search for key-like tokens | No `AIza...` token or tracked keystore/`.env` found in history search. This is limited to search patterns; it does not prove no secret ever existed |
| Archived ASP.NET Core source | Preserved at branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0` (commit `e425560`), not in `main`; old `server/.env` is not tracked |

## Findings and actions

1. **Public build contains no secret keys.** The APK is standalone; guests use on-device Qwen (after download) or the rule-based coach. Signed-in users use the Supabase Edge Function `ai-chat` with their session JWT; the Gemini key stays in Supabase function secrets. The publishable key is public by design.
2. **Signing:** No production release keystore is configured in this environment. The release APK is signed with the existing Android debug key for in-place update compatibility. A debug-signed APK is not production-store signed. Create and safeguard a real release keystore before store distribution; switching signer later will not install over this build.
3. **No separately hosted proxy secret.** The old shared proxy key and `X-Install-Id` header were removed from `main`. They exist only in the archived branch. Do not re-introduce a shared client secret; user-scoped session JWTs and RLS are the authorization model.
4. **Old direct-key builds:** Earlier repository docs mention private direct-Gemini APKs (build 4023). No such key was found in the current tree, tracked files or the 0.8.0 APK. If a real Gemini key was ever embedded in any previously shared APK or commit outside this search, rotate that key in Google Cloud. Deleting a file does not revoke an exposed key.
5. **Removed unused code:** The ASP.NET Core `server/` tree, `install_id_service.dart`, Azure workflow and old helper scripts were removed from `main`, reducing active attack surface and maintenance.
6. **Edge Function safety:** The function validates body size, turn count, per-turn length, total length and model-name regex; enforces a default 20 requests per 5 minutes per user; maps Gemini safety blocks to `CONTENT_BLOCKED`; never logs message text.

## Remaining limits

- Physical-device keystore, screen lock, backup/restore and extraction-resistance checks: NOT TESTED YET.
- Hosted Supabase migrations 0002/0003, Edge Function deployment, live JWT/rate-limit/safety tests, hosted RLS penetration tests: NOT TESTED YET.
- Deno local type check: NOT RUN locally (Deno not installed). The CI step `deno check` passed in run `52992845425`.
- Dart package vulnerability rescan for 0.8.0: NOT RE-RUN in this round.
- Secret scanning cannot guarantee absence of every possible credential format.
