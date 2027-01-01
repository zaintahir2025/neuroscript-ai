# NeuroScript AI 0.8.1 — Pre-release for physical-device testing

Date: 2027-01-01. Status: pre-release, not production-ready.

## Changes in 0.8.1

- Sync counters fixed: pulled rows are counted as pulled, pushed rows as pushed.
- Sync is single-flight, incremental, paginated, retries temporary network errors with bounded backoff, and stores the last successful sync time (shown on Profile).
- Sync runs quietly on sign-in, on app resume and after note, study set or profile changes.
- Deletes and renames bump `updated_at`, so tombstones and edits are sent by incremental sync.
- Chat history sync is opt-in and off by default (Settings > Account and sync > Sync chat history).
- Release builds keep cloud AI off because Gemini API Additional Terms (effective 2026-03-23) require API users to be 18+ and forbid apps likely used by under-18s. On-device Qwen and the rule-based coach stay available. Adult-only evaluation builds can set `--dart-define=CLOUD_AI_ADULT_EVALUATION=true`.
- Version 0.8.1+8001.

## Checks

- `flutter analyze`: no issues found.
- `flutter test`: 66 passed, 0 failed.
- `dart format --output=none --set-exit-if-changed lib test`: 0 changed.
- Edge Function unchanged since the live checks on 2027-01-01 (401 without auth, 200 signed-in message, 429 after 20 requests, temporary account deleted).

## APK

- Path: `apk/NeuroScript.apk`
- Package: `ai.neuroscript.app`, versionName `0.8.1`, versionCode `8001`, minSdk 26, targetSdk 36.
- Size: 66,742,005 bytes.
- SHA-256: `60a1041ad5c33c8f402ef796ea7f876e914de8468e92d7460e44f29207e58685`.
- Signed with the Android debug key (same key as earlier debug-signed builds). Production release signing keystore is not available.
- No Gemini key, Supabase secret key or service role key found in the compiled Dart libraries. The Supabase publishable key is public by design.

## Not verified yet

- Install and run on a physical Android device or emulator: auth flows, deep links, sync between two devices, Qwen download/inference, OCR, TTS/STT, TalkBack, 200% text size, dark mode.
- Production signing and upgrade from a differently signed APK will require an uninstall, which removes local app data.
