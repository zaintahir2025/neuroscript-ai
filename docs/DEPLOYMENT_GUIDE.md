# Deployment Guide — Supabase (approved backend) and Android APK

Date: 2026-12-31. Version 0.8.0. The approved cloud backend is **Supabase** (Auth, Postgres, Storage, Edge Functions). Microsoft Azure and a separately hosted ASP.NET Core service are no longer required (ADR-007). The old proxy source is preserved in branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0`.

## 1. Prerequisites

- Flutter `>=3.47.5` and Dart `^3.13.4`
- Android SDK (minSdk 26, target SDK 36)
- Supabase CLI 3.8.0+ and a logged-in account (`supabase login`) or `SUPABASE_ACCESS_TOKEN`
- A Gemini API key for the Edge Function secret

## 2. Supabase project setup (project `tzkcgkdfykhhwvenfemc`)

1. Sign in: `supabase login`
2. Link the project: `supabase link --project-ref tzkcgkdfykhhwvenfemc`
3. Apply migrations 0001–0003: `supabase db push`
   - `0001_init_neuroscript.sql`: tables, RLS, Storage bucket `profile-avatars`
   - `0002_study_sets_and_account_deletion.sql`: `study_sets`, stricter `chat_messages` RLS, revoked anon grants, `delete_my_account()`
   - `0003_ai_rate_limit_and_grants.sql`: `ai_rate_limits`, `consume_ai_rate_limit()`
4. Set Edge Function secrets:
   ```bash
   supabase secrets set GEMINI_API_KEY=<key> GEMINI_MODEL=gemini-3.5-flash-lite AI_RATE_LIMIT=20
   ```
   Never commit these values or place them in the app.
5. Deploy the function:
   ```bash
   supabase functions deploy ai-chat
   ```
   Gateway JWT verification is set in `supabase/config.jsonc` (`functions.ai-chat.verify_jwt = true`).

**Status:** steps 1–5 were **NOT DONE** by the build agent (no Supabase access token on the build host). The function is **NOT DEPLOYED YET** and migrations 0002/0003 are **NOT APPLIED YET**. Run the steps above before claiming live cloud support.

## 3. App configuration

- `lib/core/app_config.dart` holds the public Supabase URL, publishable key, the Edge Function URL (`/functions/v1/ai-chat`) and the default Gemini model name for the optional personal-key path.
- The public release APK must not contain any secret key. The only Supabase key in the app is the publishable key. No proxy key exists anymore.
- Optional personal Gemini key: entered by the user in Settings and kept in secure storage on the device.

## 4. Build and verify the APK

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # only after Drift schema changes
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --release --no-pub
```

CI (`.github/workflows/ci.yml`) runs format check, analyze, tests, Deno type check of `supabase/functions/ai-chat/index.ts`, and a debug APK build. No Azure or .NET steps remain on `main`.

## 5. Local Edge Function testing (optional)

With Docker and Deno available, `supabase start` and `supabase functions serve ai-chat --env-file supabase/.env.local` can run the function locally. This was **NOT TESTED YET** on the build host (Deno not installed).

## 6. Rollback

- App: reinstall the previous APK.
- Edge Function: redeploy the previous function version from Supabase dashboard/CLI.
- ASP.NET Core reference: check out branch `archive/aspnet-core` or tag `archive-aspnet-core-0.7.0` (commit `e425560`), which contains the old `server/` tree. It is not part of `main`.

## 7. Verification status

- Flutter format/analyze/tests: verified (see `TESTING_REPORT.md`, `docs/evidence/`).
- Deno type check: passed in CI run `52992845425`; NOT RUN locally.
- Hosted migration, Edge Function deployment, live auth/sync/Edge AI: **NOT TESTED YET**.
- APK install on a device: **NOT TESTED YET** (no device attached during this run).
