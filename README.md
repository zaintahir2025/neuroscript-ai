# NeuroScript AI

NeuroScript AI is an inclusive, AI-powered learning assistant for students with different learning needs in school, college, university and other learning environments. It supports ADHD, autism, dyslexia and general learners. Profiles are optional presentation preferences, not diagnoses. The app does not diagnose, assess or treat any condition.

Version: **0.8.0** (Android version code 8000). Package: `ai.neuroscript.app`. Local APK: `apk/NeuroScript.apk` (not tracked in Git).

## What the app does

- **Home dashboard.** Greeting, continue studying, quick actions, real library counts, reading-comfort controls and AI status.
- **AI Chat.** Ask in your own words or send notes as text, a PDF or a photo. Photo text uses on-device Google ML Kit OCR; PDF text is read on the device. The student checks extracted text before sending.
- **Interactive study tools.** Assistant replies with Flashcards, Check yourself or Mind map sections show buttons to open a real flashcard player, short-answer quiz or mind map. Sets can be saved to the Study Library. The quiz compares answers by simple word overlap and records the learner's own check, not a grade.
- **Study Library.** Saved notes and study sets, search and filters, create/edit/delete, PDF or photo import into a note, read-aloud, and "Ask assistant about these notes".
- **Profile and optional account.** Guest use works fully offline. Sign in with Supabase email/password to sync profile details, reading settings, notes, study sets and chats. Edit profile, change email, reset password, sign out and full account deletion. Guest and account data stay separate on the same device.
- **Accessibility by choice.** General, ADHD, Dyslexia and Autism presentation presets; text size 100–200%; line spacing 1.3–2.0; letter spacing 0–2.0; reading ruler; focus mode; high contrast; reduced motion; read-aloud with passage highlighting; voice typing. Navigation stays visible at large text sizes.
- **Reply language.** English, Roman Urdu or Urdu.
- **Honest source labels.** Replies show whether they came from the Supabase Edge Function, Gemini (personal key), the on-device Qwen model, the rule-based coach or a safety notice.
- **AI setup in one place.** A single AI Setup sheet from chat, Home and first-time prompts explains cloud AI, the offline model (Qwen3 0.6B, about 397 MB, downloaded on request) and the always-available rule-based coach.

## Answer sources and offline behavior

1. **Cloud AI (optional, after explicit consent):** signed-in users use the approved Supabase Edge Function `ai-chat` (session JWT, server-side Gemini key). Guests may use the optional personal Gemini key path with a key stored in secure storage. The public APK has no embedded Gemini key.
2. **On-device Qwen3 0.6B (English):** downloaded inside the app from a pinned Hugging Face URL. Checks size and SHA-256. Resumable, pausable, removable, importable. Runs on CPU with `llamadart`.
3. **Rule-based coach:** always available offline, answers only from the learner's notes, supports English, Roman Urdu and Urdu.

Fallback order: Supabase Edge Function (signed-in) / direct Gemini (personal key) → Qwen (English) → rule-based coach. Safety-blocked cloud replies are never replaced by another provider.

## Build and test

```bash
flutter pub get
dart run build_runner build
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --release --no-pub
```

Current results (2026-12-31): analyzer clean; **54 Flutter tests passed**; Deno type check runs in CI (not run locally; Deno not installed). See `docs/TESTING_REPORT.md` and `docs/evidence/`.

## Supabase setup (approved backend: Auth, Postgres, Storage, Edge Functions)

The app uses the hosted Supabase project through the publishable key only. The repository contains three migrations and one Edge Function:

1. `supabase/migrations/0001_init_neuroscript.sql`
2. `supabase/migrations/0002_study_sets_and_account_deletion.sql`
3. `supabase/migrations/0003_ai_rate_limit_and_grants.sql`
4. `supabase/functions/ai-chat/index.ts` (Deno TypeScript; JWT-gated; per-user rate limit; server-side Gemini key)

The earlier ASP.NET Core proxy was replaced after supervisor approval (see `docs/adr/ADR-007-supabase-edge-functions-approved.md`). Its source is preserved in branch `archive/aspnet-core` and tag `archive-aspnet-core-0.7.0` (commit `e425560`). Microsoft Azure is not required.

Apply migrations and deploy the function with the Supabase CLI after `supabase login`:

```bash
supabase link --project-ref tzkcgkdfykhhwvenfemc
supabase db push
supabase secrets set GEMINI_API_KEY=<key> GEMINI_MODEL=gemini-3.5-flash-lite AI_RATE_LIMIT=20
supabase functions deploy ai-chat
```

**NOT DONE YET** by the build agent (no CLI login token). Until then cloud AI through the Edge Function returns a setup error, in-app account deletion reports that the server function is missing, and cloud sync of study sets is not complete.

Email confirmation is disabled in the current development project. The app also handles the confirmation-enabled flow by showing a "check your email" message.

## Privacy and security

- Local chats, notes, study sets and preferences are in encrypted Drift/SQLite (sqlite3mc in SQLCipher-compatible mode; key in `FlutterSecureStorage`; fail-closed check).
- `android:allowBackup="false"`.
- Photos and PDFs are read on device. Only extracted text is saved.
- Personal Gemini keys and model files are never synced or logged.
- Guest data and signed-in account data use separate owner ids on the same device.
- RLS scopes every cloud row to `auth.uid()`; anonymous table access is revoked in migration 0002.
- See `docs/PRIVACY_AND_SECURITY.md` and `docs/SECURITY_AUDIT.md`.

## Known limitations (honest status)

- **NOT TESTED YET:** APK install/launch on a physical phone or emulator in this round; live sign up/sign in/session restore/password reset; cross-device sync; account deletion against hosted Supabase; 397 MB model download and Qwen inference on a phone; camera/gallery OCR accuracy; TTS/STT; hardware-backed keystore; iOS build.
- **NOT VERIFIED YET:** RLS and cross-account tests against live Supabase.
- **CI:** GitHub Actions run `52992845425` passed for both jobs (Flutter/Deno/debug APK and Markdown lint/link check). The first run failed on two Markdown lint errors; both were fixed in commit `6b35433`.
- **Signing:** APK uses the existing debug certificate for in-place updates, not a production release keystore.
- Accessibility conformance, performance benchmarks and learning outcomes are **NOT MEASURED YET**.
- The API-key BYOK path is for eligible adult/developer testing. Gemini Developer API age terms and school-age suitability must be checked before student-facing cloud use.
- Supervisor approval for the migration from ASP.NET Core to Supabase Edge Functions is **APPROVED** (reported by the project team on 2026-12-31; recorded in ADR-007). No written approval file is stored in this repository.
- **NOT DONE YET:** hosted Supabase migrations 0002/0003, Edge Function deployment, live Edge AI request and rate-limit check, Deno local type check.

## Documentation

- [Final implementation report (25-point review)](docs/FINAL_IMPLEMENTATION_REPORT.md)
- [Documentation index](docs/README.md)
- [Architecture](docs/ARCHITECTURE.md), [API](docs/API.md), [Tech stack](docs/TECH_STACK.md), [Requirements](docs/requirements.md)
- [ADR-007: Supabase Edge Functions approved](docs/adr/ADR-007-supabase-edge-functions-approved.md), [Architecture diagrams](docs/diagrams/architecture.md)
- [Accessibility](docs/ACCESSIBILITY_DESIGN.md), [AI fallback](docs/AI_FALLBACK_ARCHITECTURE.md), [Study assistant guide](docs/STUDY_ASSISTANT.md)
- [Testing report](docs/TESTING_REPORT.md), [Changelog](CHANGELOG.md), [Third-party notices](THIRD_PARTY_NOTICES.md)
