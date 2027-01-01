# Privacy and Security

Date: 2026-01-01. Version 0.8.1. Approved cloud backend: Supabase (ADR-007).

NeuroScript AI may be used by learners who are children. Guest mode collects no account data and the app has no ads, analytics or tracking. Accounts and cloud sync are optional and opt-in.

## What stays on the device

- Chat history, notes, study sets, profile details and reading preferences are stored in an encrypted local SQLite database (Drift + sqlite3mc in SQLCipher-compatible mode). The 256-bit key is in `FlutterSecureStorage`. Encryption setup fails closed.
- Guest data uses owner id `'local'`. Signed-in accounts use their Supabase user id. Queries filter by owner, so accounts on the same device do not read each other's cached chats, notes, study sets or profile details.
- Photos and PDFs are read on device (Google ML Kit OCR / PDF text extraction). Only extracted text is saved.
- Qwen model files live in private app storage and are never uploaded or synced.

## When data leaves the device

- **Cloud AI (optional, off in release builds):** Gemini API Additional Terms (effective 2026-03-23) require API users to be 18 or older and forbid use in apps directed to, or likely accessed by, people under 18. NeuroScript AI is for school learners, so release builds keep cloud AI off (`AppConfig.allowCloudAi` is false unless built with `--dart-define=CLOUD_AI_ADULT_EVALUATION=true` for a supervised adult-only evaluation build). When enabled, after explicit consent, message text, recent chat turns and attached note text go to Gemini through the Supabase Edge Function `ai-chat` (signed-in users, session JWT) or directly with a personal key. The Edge Function receives a study-style instruction and language code, not disability labels. The public APK has no embedded Gemini key. Photos/PDF files are not uploaded.
- **Account and sync (optional):** when the learner signs in, Supabase stores profile details, learning preferences, accessibility settings, notes and study sets, scoped by RLS to `auth.uid()`. Chat sessions and messages sync only after the learner turns on "Sync chat history" in Settings (off by default). Personal Gemini keys, model files and raw PDFs/photos are not synced. Email delivery for sign up/reset uses Supabase Auth.
- **Model download:** fetches the pinned Qwen3 0.6B GGUF over HTTPS from Hugging Face and checks exact size and SHA-256. No personal data is sent.

## Authentication and account deletion

- Supabase publishable key is the only Supabase credential in the client. No service-role key is in the app.
- `delete_my_account()` is a `security definer` SQL function that checks `auth.uid()` and deletes the `auth.users` row; owned rows cascade. Execute is granted to `authenticated` only. Hosted Supabase blocks direct deletes on `storage.objects`, so the function must not delete storage rows (migration 0004); the current app has no avatar upload, so no storage objects exist. A future avatar feature must remove files through the Storage API before calling the RPC. The app calls the RPC, then clears that owner's local data and signs out. If the migration is not applied, the app shows an error and does not claim success.
- Password reset and email change use Supabase Auth flows; raw passwords are never stored or logged by the app.

## Database security (migration 0002)

- RLS enabled on all user tables with `auth.uid()` owner policies.
- `chat_messages` insert requires the parent `chat_sessions` row to belong to the same user and not be deleted.
- `anon` table privileges revoked; `authenticated` granted select/insert/update/delete.
- Size constraints on note content, profile display name and study set payload.
- Indexes on `(user_id, updated_at)` and message session/created columns.

## Backend security (Supabase Edge Function `ai-chat`)

- Gateway JWT verification (`verify_jwt: true`) plus `auth.getUser()` inside the function; only signed-in users can call it.
- Input limits: 1–12 turns, 1–6,000 chars per turn, ≤ 48,000 chars total, body ≤ 256 KB, model name regex check.
- Durable per-user rate limit in Postgres (`consume_ai_rate_limit()`, migration 0003; default 20 requests per 5 minutes). The rate-limit table has RLS enabled and no client grants.
- Server-side `GEMINI_API_KEY` secret only; no key is returned to clients or logged.
- Stable error codes; safety blocks mapped to `CONTENT_BLOCKED`; metadata-only logs (no message text).
- The earlier ASP.NET Core proxy (`X-Api-Key` shared secret) is archived in branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0` and is no longer part of the active app.

## Permissions and backup

Android manifest: INTERNET, ACCESS_NETWORK_STATE, CAMERA, RECORD_AUDIO (only on user action). `android:allowBackup="false"`. External storage permission removed. Runtime permission flows on a physical device are NOT TESTED YET.

## Verified on hosted Supabase (2027-01-01)

- Migrations 0001-0004 applied to hosted project `tzkcgkdfykhhwvenfemc`; `supabase migration list --remote` shows all matched.
- Edge Function `ai-chat` deployed (ACTIVE, version 1). Live checks: no-auth POST returned 401 `UNAUTHORIZED`; OPTIONS returned 204; direct Gemini check returned 200. With a temporary signed-in account: one chat message returned 200; after 20 requests the 21st returned 429 `RATE_LIMITED`; the temporary account was deleted with `delete_my_account` (204) and its old token then returned 403.
- Cross-account RLS isolation is enforced by policies and was not re-tested with two accounts after the last migration.

## NOT VERIFIED YET

- Physical-device keystore, encrypted database extraction resistance, real-device account deletion behavior.
- Supabase project Auth settings (redirect URLs, email templates, deep links on a device) and secret rotation (the earlier Supabase access token should be rotated).
- Two-account live RLS isolation and cross-device sync were not run from the app in this session.
- No method can guarantee every future vulnerability is absent.
