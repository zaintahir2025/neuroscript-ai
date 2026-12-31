# Privacy and Security

Date: 2026-12-31. Version 0.8.0. Approved cloud backend: Supabase (ADR-007).

NeuroScript AI may be used by learners who are children. Guest mode collects no account data and the app has no ads, analytics or tracking. Accounts and cloud sync are optional and opt-in.

## What stays on the device

- Chat history, notes, study sets, profile details and reading preferences are stored in an encrypted local SQLite database (Drift + sqlite3mc in SQLCipher-compatible mode). The 256-bit key is in `FlutterSecureStorage`. Encryption setup fails closed.
- Guest data uses owner id `'local'`. Signed-in accounts use their Supabase user id. Queries filter by owner, so accounts on the same device do not read each other's cached chats, notes, study sets or profile details.
- Photos and PDFs are read on device (Google ML Kit OCR / PDF text extraction). Only extracted text is saved.
- Qwen model files live in private app storage and are never uploaded or synced.

## When data leaves the device

- **Cloud AI (optional):** after explicit consent, message text, recent chat turns and attached note text go to Gemini through the approved Supabase Edge Function `ai-chat` (signed-in users, session JWT) or directly with a personal key. The Edge Function receives a study-style instruction and language code, not disability labels. The public APK has no embedded Gemini key. Photos/PDF files are not uploaded.
- **Account and sync (optional):** when the learner signs in and syncs, Supabase stores profile details, learning preferences, accessibility settings, notes, study sets, chat sessions and messages, scoped by RLS to `auth.uid()`. Personal Gemini keys, model files and raw PDFs/photos are not synced. Email delivery for sign up/reset uses Supabase Auth.
- **Model download:** fetches the pinned Qwen3 0.6B GGUF over HTTPS from Hugging Face and checks exact size and SHA-256. No personal data is sent.

## Authentication and account deletion

- Supabase publishable key is the only Supabase credential in the client. No service-role key is in the app.
- `delete_my_account()` is a `security definer` SQL function that checks `auth.uid()`, removes the user's avatar objects and deletes `auth.users` row; owned rows cascade. Execute is granted to `authenticated` only. The app calls it via RPC, then clears that owner's local data and signs out. If the migration is not applied, the app shows an error and does not claim success.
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

## NOT VERIFIED YET

- Migrations 0002 and 0003 not yet applied to hosted Supabase; live RLS/cross-account tests not run.
- Edge Function `ai-chat` not deployed yet; live JWT/rate-limit/safety/secret tests not run.
- Physical-device keystore, encrypted database extraction resistance, deletion behavior.
- Supabase project Auth settings (redirect URLs, email templates) and secret rotation.
- No method can guarantee every future vulnerability is absent.
