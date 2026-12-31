# Data Model

Date: 2026-12-30. Version 0.8.0. Approved cloud backend: Supabase (ADR-007).

## Local encrypted database (Drift, schema version 4)

| Table | Key | Columns | Notes |
|---|---|---|---|
| `user_profiles` | `id` autoincrement | `profile_type`, `theme_settings` JSON, `created_at` | Presentation preset and reading preferences (`scale`, `lineHeight`, `spacing`, `motion`, `contrast`, `ruler`, `focus`, `language`) |
| `account_profiles` | `owner_id` | `display_name`, `email`, `education_level`, `grade_or_semester`, `subjects_json`, `learning_goals`, `preferred_language`, `explanation_style`, `updated_at` | One row per owner (`local` guest or Supabase user id) |
| `chat_sessions` | `session_id` uuid | `owner_id`, `title`, `profile`, `created_at`, `updated_at`, `deleted_at` | Soft delete; filtered by owner |
| `chat_messages` | `message_id` uuid | `session_id` FK cascade, `role`, `content`, `attachments_json`, `answer_source`, `created_at` | Attachments store extracted text only |
| `notes` | `note_id` uuid | `owner_id`, `title`, `content`, `source` (`typed`/`pdf`/`photo`/`cloud`), `created_at`, `updated_at`, `deleted_at` | Soft delete |
| `study_sets` | `set_id` uuid | `owner_id`, `type` (`flashcards`/`quiz`/`mindmap`), `title`, `payload_json`, `source`, `created_at`, `updated_at`, `deleted_at` | Payload: `cards` / `questions` / `map`, plus optional `lastCheck` |

Migration from schema 3: creates `account_profiles`, `notes`, `study_sets`; adds `owner_id` (default `local`) and `deleted_at` to `chat_sessions`. Existing chats become guest (`local`) data.

## Cloud database (Supabase Postgres, RLS on all tables)

- `profiles(id -> auth.users)`: display name, education level, grade/semester, preferred language, learning goals, explanation style.
- `learning_preferences(user_id -> auth.users)`: subjects array, goals, explanation style.
- `accessibility_settings(user_id -> auth.users)`: text scale, line height, letter spacing, reduced motion, high contrast, reading ruler, focus mode.
- `notes(id, user_id)`: title, content, timestamps, `deleted_at`.
- `study_sets(id, user_id, type, title, payload jsonb, source, timestamps, deleted_at)` — added in migration 0002.
- `chat_sessions(id, user_id, title, timestamps, deleted_at)`.
- `chat_messages(id, session_id, user_id, role, content, created_at)`.
- `ai_rate_limits(user_id uuid, window_start timestamptz, count integer, primary key(user_id, window_start))` — added in migration 0003; RLS enabled, no client grants; written only by `consume_ai_rate_limit()`.
- Storage bucket `profile-avatars` (private, folder per user id).

All user tables use owner policies `auth.uid() = id/user_id`. `chat_messages` insert also checks parent session ownership. Migration 0002 revokes anon access and adds size checks. Migration 0003 adds the durable per-user AI rate-limit table and `consume_ai_rate_limit()` security-definer function (execute granted to `authenticated` only). `delete_my_account()` removes storage objects and the auth user (cascade deletes all related rows).

The owner-scoped queries and last-write-wins `updated_at` merge logic live in `lib/services/sync_service.dart`. Personal keys and model files have no cloud table by design.
