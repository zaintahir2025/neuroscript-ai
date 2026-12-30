# Security Audit — 0.6.0 Final Release

Date: 2026-12-31. Scope: repository source, current Git history patterns, dependencies and the built `apk/NeuroScript.apk`.

## Checks performed

| Check | Result |
|---|---|
| Current source secret pattern scan (`AIza...`, `ghp_...`, `github_pat_...`, private key blocks) | No matches outside excluded build dirs/APKs |
| APK extraction scan (all entries) for the same patterns | No matches |
| APK entries for `.env`, keystore, `.gguf`, `.onnx`, nested APK | None found |
| `apksigner verify --print-certs` | Verifies; v2 signature; signer `CN=Android Debug`, SHA-256 `2df89ba7a928e031a3326d9ef59ff06e0b8c75f836df6446f8a512e251800523` |
| Build defines | Release APK built with no `GEMINI_API_KEY`, `API_KEY` or `PROXY_URL` define |
| Tracked keystores/env files | None; `.gitignore` excludes `.env*`, `*.jks`, `*.keystore`, `key.properties`, `*.apk`, models and build dirs |
| TLS/cleartext config | No cleartext traffic exception or TLS bypass in the public build; default proxy URL is `https://localhost:5001` but no proxy key is configured so no network AI call is enabled |
| NuGet vulnerabilities | `dotnet list ... package --vulnerable --include-transitive`: no vulnerable packages reported |
| Git history search for key-like tokens | No `AIza...` token or tracked keystore/`.env` found in history search. This is limited to search patterns; it does not prove no secret ever existed |

## Findings and actions

1. **Public build contains no online credentials.** The APK is standalone and uses on-device Qwen (after download) or the rule-based coach. The online Gemini path is unavailable unless a private build is configured with a trusted proxy URL and key.
2. **Signing:** No production release keystore is configured in this environment (`NEUROSCRIPT_RELEASE_STORE` and related variables unset). The release APK is signed with the existing Android debug key. This matches the previously tracked APK's signer and allowed the tested in-place update from 0.4.2. A debug-signed APK is not production-store signed. Create and safeguard a real release keystore before store distribution; switching signer later will not install over this build.
3. **No reusable proxy secret embedded.** The proxy shared key was not embedded. A future configured build must not ship the server proxy key or Gemini key in a public APK; prefer a user-scoped token service or deployed proxy with its own protection.
4. **Old direct-key builds:** Earlier repository docs mention private direct-Gemini APKs (build 4023). No such key was found in the current tree, tracked files or the 0.6.0 APK. If a real Gemini key was ever embedded in any previously shared APK or commit outside this shallow search, rotate that key in Google Cloud. Deleting a file does not revoke an exposed key.
5. **Removed unused native code:** Unused ONNX/MiniLM class, model and dependency were removed, reducing attack surface and APK size.

## Remaining limits

- Physical-device keystore, screen lock, backup/restore and extraction-resistance checks: NOT TESTED YET.
- Deployed proxy TLS, secrets management, multi-instance rate limiting and log retention: NOT TESTED.
- Secret scanning cannot guarantee absence of every possible credential format.
