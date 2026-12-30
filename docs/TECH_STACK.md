# Technical Stack and Dependency Manifest

Date: 2026-12-31. Versions are the actual constraints in this repository, not a claim that every package is the newest release. Removed in the 0.6.0 cleanup: unused `mocktail`, unused ONNX Runtime Android and the unused MiniLM model/Kotlin comparison code.

## Core stack

| Area | Package / tool | Version | Status |
|---|---|---|---|
| Mobile framework | Flutter / Dart | Flutter >=3.47.5, Dart ^3.13.4 | Implemented; Android and iOS targets only |
| State management | `flutter_riverpod` | 3.5.0 | Implemented |
| Routing | `go_router` | 18.1.4 | Implemented |
| Local database | `drift` / `drift_dev` | 2.35.4 / 2.35.3 | Implemented; schema version 3 |
| Encryption | `sqlite3` + `sqlite3mc` hook | 3.9.1 | Implemented in SQLCipher-compatible mode; fail-closed check |
| Key storage | `flutter_secure_storage` | 11.2.0 | Implemented; physical device NOT TESTED YET |
| Hashing | `crypto` | ^3.0.6 | Implemented |
| Secure IDs | `uuid` | ^4.6.0 | Implemented |
| Paths/files | `path`, `path_provider` | ^1.9.1, ^2.1.6 | Implemented |
| HTTP | `http` | ^1.6.0 | Implemented for Gemini/proxy calls and model download |
| OCR | `google_mlkit_text_recognition` | 1.0.3 | Sole OCR engine; on-device; accuracy NOT MEASURED YET |
| Camera/gallery | `image_picker`, `file_selector` | ^1.2.4, ^1.0.3 | Implemented; device flow NOT TESTED YET |
| PDF text | `syncfusion_flutter_pdf` | ^31.2.12 | Implemented for text-based PDFs; scanned PDFs may yield little text |
| On-device model runtime | `llamadart` | 0.13.2 | Implemented; pure CPU inference |
| On-device model | Qwen3 0.6B Instruct Q4_K_M GGUF from Hugging Face `unsloth/Qwen3-0.6B-GGUF` | 396,705,472 bytes, SHA-256 `ac2d97712095a558e31573f62f466a3f9d93990898b0ec79d7c974c1780d524a` | Downloaded on first local use into private storage after size/hash check; independent of backend after download; physical device flow NOT TESTED YET |
| Rule-based offline coach | `OfflineStudyCoach` | App code | Implemented; used when local model unavailable and for Roman Urdu/Urdu |
| Read aloud | `flutter_tts` | 4.2.5 | Implemented; device behavior NOT TESTED YET |
| Dictation | `speech_to_text` | 7.5.0 | Implemented; user started; device behavior NOT TESTED YET |
| Backend | ASP.NET Core .NET | 10.0 | Implemented; optional proxy; mock and Gemini providers |
| Backend tests | xUnit / WebApplicationFactory | 2.9.3 / 10.0.0 | Implemented |
| CI | GitHub Actions | `.github/workflows/ci.yml` | Configured; result depends on remote run |

## Removed or not present

- No `camera` plugin, pure-Dart `image` preprocessing pipeline, Tesseract, web bridge, ONNX/MiniLM, seed JSON lessons, or flashcard scheduler UI in the current chat worktree. Older docs and evidence mention them as project history.
- No Firebase, Supabase, external database, ads or analytics.
- No additional backend package for Swagger/OpenAPI.

## Platform targets

- Android: `applicationId ai.neuroscript.app`, actual `minSdk = 26`, target SDK from Flutter (36 in the 0.6.0 build), universal release APK with supported native ABIs.
- iOS: source wrapper uses iOS 15.5; iOS builds are NOT TESTED (Windows environment).
- Web, Windows, macOS, Linux: out of scope and absent.

## Public vs online configuration

The public APK is built with no `GEMINI_API_KEY`, no `API_KEY` and no `PROXY_URL`. It uses on-device Qwen (English) and the rule-based coach. Online Gemini requires a private configured build pointing at a trusted HTTPS proxy that holds `GEMINI_API_KEY`; no deployed proxy URL is verified. A build-time direct Gemini key is private-only and must not be distributed.
