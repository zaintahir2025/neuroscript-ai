# System Architecture

Date: 2026-12-31. Version 0.8.0. This document describes the current worktree and the supervisor-approved Supabase backend (ADR-007).

## Overview

NeuroScript AI is a Flutter mobile app (Android/iOS) with two optional services: an on-device Qwen3 0.6B model for English offline replies and **Supabase** for accounts, cloud sync and managed cloud AI. The approved cloud backend is the Supabase Edge Function `ai-chat` (Deno TypeScript) together with Supabase Auth, Postgres with RLS and Storage. Microsoft Azure and separately hosted ASP.NET Core services are no longer required. The earlier ASP.NET Core source is preserved in Git history on branch `archive/aspnet-core` and tag `archive-aspnet-core-0.7.0` (commit `e425560`).

## App layers

- `lib/main.dart`: starts a guarded zone, initializes Supabase with the project URL and publishable key from `AppConfig`, applies profile theme and text scaling, respects reduced motion.
- `lib/core/app_config.dart`: public Supabase URL/publishable key, Edge Function URL (`/functions/v1/ai-chat`), optional direct Gemini model name, app version. No secret key is compiled into the app.
- `lib/core/routing/app_router.dart`: GoRouter routes:
  - `/splash`, `/onboarding`, `/profile_select`
  - `/home`, `/chats`, `/chat/:id`
  - `/library`, `/library/new_note`, `/library/note/:id`, `/library/set/:id`
  - `/profile`, `/profile/edit`, `/settings`, `/login`, `/signup`
  - Guard: first-run users go to onboarding; users with a saved preset land on `/home`.
- `lib/features/providers.dart`: Riverpod providers for database, repositories, config, profile, chat, study library, auth owner (`dataOwnerProvider` = Supabase user id or `'local'`), session token (`edgeAccessTokenProvider`), accessibility preferences, AI settings and services.
- `lib/features/`: `home`, `chat`, `library` (library, note editor, study set, interactive players), `profile` (profile, edit profile), `auth`, `onboarding`, `settings`, `common` (bottom navigation, read-aloud, dictation, AI setup sheet), `splash`.
- `lib/services/`: `ai_chat_service` + `ai_orchestration` (routing, retries, circuit breaker), `offline_study_coach`, `local_llm` (Qwen manager/inference), `ai_settings_service` (personal key/consent in secure storage), `auth_service` (Supabase auth + account deletion RPC), `sync_service` (pull/push), `study_material_parser` (reply → flashcards/quiz/mind map), `image_text_ocr`, `pdf_extractor`.
- `lib/data/database/`: encrypted Drift/SQLite (`sqlite3mc`, SQLCipher-compatible mode, fail-closed). Schema version 4 tables: `user_profiles`, `account_profiles`, `chat_sessions`, `chat_messages`, `notes`, `study_sets`.
- `lib/data/repositories/`: `profile_repository` (preset + account profile), `chat_repository` (owner-scoped, soft delete), `study_repository` (notes and study sets, owner-scoped, soft delete).

## Reply routing

1. If cloud AI is configured (signed-in Supabase session for the Edge Function, or a personal Gemini key) and consent is on and not offline-only, and the circuit allows: try the Edge Function or direct Gemini with timeouts, bounded retries, Retry-After and safety handling.
2. On failure/unavailable, for English try on-device Qwen if the model is downloaded and verified.
3. Otherwise use the deterministic rule-based coach (English, Roman Urdu, Urdu).
4. Safety blocks return a safety notice and never fall back.
5. Reply labels show the actual source: `Supabase Edge Function`, `Gemini` (personal key), `On-device model`, `On-device coach`, or `Safety notice`.

## Study material flow

Assistant replies are parsed deterministically into flashcards (Q/A), quiz questions (numbered questions plus Answers section) and a mind map (nested bullets). No facts are added. Chips on the reply save the set (owner-scoped) and open the interactive player. Notes can be typed or imported from PDF/photo, edited, saved, read aloud, deleted and sent to chat.

## Cloud (approved): Supabase only

- **Supabase Auth**: email/password, session persistence via SDK, password reset, email change, account deletion.
- **Supabase Postgres with RLS**: `profiles`, `learning_preferences`, `accessibility_settings`, `notes`, `chat_sessions`, `chat_messages`, `study_sets`, plus internal `ai_rate_limits` (no client grants); private `profile-avatars` bucket. Migration `0002` adds `study_sets`, parent-session check on message inserts, explicit grants and `delete_my_account()`. Migration `0003` adds `ai_rate_limits` and `consume_ai_rate_limit()`.
- **Supabase Edge Function `supabase/functions/ai-chat/index.ts`**: verifies the signed-in user JWT, validates input limits, calls `consume_ai_rate_limit()`, calls Gemini with the server-side `GEMINI_API_KEY` secret, maps safety and upstream errors to stable codes, and logs metadata only. It never exposes the Gemini key and never sends disability labels.
- **SyncService**: owner-scoped pull-before-push with `updated_at` last-write-wins for profile, preferences, notes and study sets. Chat sessions and messages sync only after explicit opt-in. Sync is incremental, paginated, single-flight and retries temporary errors with bounded backoff; it runs on sign-in, after changes and on app resume. Personal API keys and Qwen model files are never synced.
- Local data stays in the encrypted Drift database; cloud is optional and guests work offline.

## Preserved history

- Original proposal PDF and midterm execution plan: unchanged in `docs/` and `docs/proposal/`.
- ASP.NET Core proxy source and tests: branch `archive/aspnet-core`, tag `archive-aspnet-core-0.7.0` (commit `e425560`). Not part of the active `main` tree.
- ASP.NET Core test results (93 passed, 1 skipped, 0 failed) are historical records for the archived branch.

## Known limits

- Hosted migrations 0002 and 0003 are NOT APPLIED YET (Supabase CLI not logged in). Edge Function is NOT DEPLOYED YET. Live auth/sync/account deletion/Edge AI NOT TESTED YET.
- Physical-device install/OCR/TTS/Qwen: NOT TESTED YET.
- iOS build: NOT TESTED (Windows host).
- Full accessibility audit and learning outcomes: NOT MEASURED YET.
