# Technical Stack and Dependency Manifest

Date: 2026-12-31. Version 0.8.0. Cloud backend approved by the FYP supervisor: Supabase Edge Functions (ADR-007).

| Area | Package / tool | Version | Status |
|---|---|---|---|
| Mobile framework | Flutter / Dart | Flutter >=3.47.5, Dart ^3.13.4 | Android and iOS targets only |
| State management | `flutter_riverpod` | 3.5.0 | Implemented |
| Routing | `go_router` | 18.1.4 | Implemented |
| Local database | `drift` / `drift_dev` | 2.35.4 / 2.35.3 | Schema version 4 |
| Encryption | `sqlite3` + `sqlite3mc` hook | 3.9.1 | SQLCipher-compatible mode; fail-closed |
| Key storage | `flutter_secure_storage` | 11.2.0 | Implemented; device NOT TESTED YET |
| Cloud backend | Supabase (`supabase_flutter`, Edge Functions, Postgres RLS, Auth, Storage) | `supabase_flutter` ^2.5.0; CLI 3.8.0 used; Deno 2 runtime | Approved architecture; live deploy NOT DONE |
| Hashing / IDs | `crypto`, `uuid` | ^3.0.6, ^4.6.0 | Implemented |
| HTTP | `http` | ^1.6.0 | Edge Function / direct Gemini and model download |
| OCR | `google_mlkit_text_recognition` | 1.0.3 | Sole OCR engine; accuracy NOT MEASURED YET |
| PDF text | `syncfusion_flutter_pdf` | ^31.2.12 | Text PDFs; scanned PDFs may yield little text |
| Camera/gallery/file | `image_picker`, `file_selector` | ^1.2.4, ^1.0.3 | Used for chat/note import |
| On-device model runtime | `llamadart` | 0.13.2 | CPU inference; single-flight |
| On-device model | Qwen3 0.6B Q4_K_M GGUF (`unsloth/Qwen3-0.6B-GGUF`, revision `50968a4468ef4233ed78cd7c3de230dd1d61a56b`) | 396,705,472 bytes, SHA-256 `ac2d97712095a558e31573f62f466a3f9d93990898b0ec79d7c974c1780d524a` | Download-on-demand into private storage; verified by size and SHA-256; device flow NOT TESTED YET |
| Read aloud | `flutter_tts` | 4.2.5 | Implemented; coordinated single reader; device NOT TESTED YET |
| Dictation | `speech_to_text` | 7.5.0 | User-started; device NOT TESTED YET |
| CI | GitHub Actions | `.github/workflows/ci.yml` | Flutter checks, Deno type check, debug APK build; passed on run 52992845425 (commit `6b35433`) |

## Cloud services (approved)

- Supabase project `tzkcgkdfykhhwvenfemc`: Auth, Postgres with RLS, private Storage bucket `profile-avatars`, and Edge Function `ai-chat`. The client uses the publishable key and the signed-in session token only.
- Edge Function: `supabase/functions/ai-chat/index.ts` (Deno TypeScript, `verify_jwt: true` in `supabase/config.jsonc`). Required server secret: `GEMINI_API_KEY`. Optional: `GEMINI_MODEL` (default `gemini-3.5-flash-lite`), `AI_RATE_LIMIT` (default 20 requests per 5 minutes per user).
- Migrations: `supabase/migrations/0001_init_neuroscript.sql`, `0002_study_sets_and_account_deletion.sql`, `0003_ai_rate_limit_and_grants.sql` (rate limit table/function). Migrations 0002 and 0003 are NOT APPLIED YET (no Supabase CLI login).
- No Microsoft Azure resources are required or created by this build. No separately hosted ASP.NET Core service is required.
- Archived: ASP.NET Core .NET 10 proxy source and 94-test suite in branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0` at commit `e425560`, kept for academic traceability. It is not built or tested on `main`.

## Not present in this worktree

ASP.NET Core `server/` directory, Azure deployment workflow, Leitner spaced-repetition scheduler UI, seed JSON study units, dedicated camera capture screen, ONNX/MiniLM note comparison, Tesseract/web bridges, ads or analytics.
