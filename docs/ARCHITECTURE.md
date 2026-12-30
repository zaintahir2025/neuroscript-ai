# System Architecture

Date: 2026-12-31. This document describes the current implemented worktree.

## Overview

NeuroScript AI is a Flutter mobile app (Android/iOS) with an ASP.NET Core .NET 10 backend proxy. The app is chat-first: the learner types notes or attaches a PDF/photo, chooses a study action, and gets a reply saved in an encrypted local database. The backend is stateless and never stores chat history.

## Flutter app layers

- `lib/main.dart`: initializes storage, applies the active profile theme, clamps text scaling (1.0–2.0) through `MediaQuery.textScaler`, and starts `MaterialApp.router`.
- `lib/core/routing/app_router.dart`: GoRouter routes with first-run onboarding guard.
- `lib/features/providers.dart`: Riverpod providers for database, config, profile, chat, and `AccessibilityPreferences`. Preferences persist as JSON in the profile row (`scale`, `lineHeight`, `spacing`, `motion`, `contrast`, `ruler`, `focus`, `language`) with backward-compatible defaults.
- `lib/core/models/profile_type.dart`: profiles General, ADHD, Dyslexia, Autism. Unknown/legacy defaults map to General. Profiles only choose a starting palette and answer style; they are not diagnoses.
- `lib/core/theme/`: palette and theme builders per profile plus high-contrast variants.
- `lib/features/onboarding/`: consent, onboarding and profile selection (default General).
- `lib/features/chat/`: session list and chat screen. Chat passes line height/letter spacing into `StudyMessageBody`, shows an optional reading ruler overlay, and hides extra prompt buttons/cards when focus mode is on.
- `lib/features/settings/`: profile picker, text size/line spacing/letter spacing sliders, reading ruler/focus mode/reduced motion/high contrast switches, reply language, privacy/about.
- `lib/core/widgets/study_message.dart`: parses simple markdown-style headings/sections and renders reply text with learner spacing.
- `lib/data/database/`: Drift schema version 3 with encrypted local DB (`sqlite3mc` SQLCipher-compatible mode, key in `FlutterSecureStorage`, fail-closed check). Tables include user profiles, chat sessions and chat messages; older legacy tables may still exist in schema history.
- `lib/services/ai_chat_service.dart`: routing chain (Gemini direct or proxy → local Qwen for English → rule-based coach) with bounded timeouts and source labels.
- `lib/services/offline_study_coach.dart`: deterministic note-based coach for local fallback and Roman Urdu/Urdu.
- `lib/services/local_llm.dart` / `model_downloader.dart`: Qwen3 0.6B GGUF downloaded on first local use from pinned HTTPS URL, size and SHA-256 checked, single job, free-memory gate, run via `llamadart`.

## Reply routing

1. If online AI is configured, try Gemini direct (`GEMINI_API_KEY`) or the proxy (`PROXY_URL`, `API_KEY`) with bounded timeout and quota/error handling.
2. On failure, missing config, offline mode or quota exhaustion, for English replies try on-device Qwen if memory/storage allow.
3. If Qwen is unavailable, times out, or language is Roman Urdu/Urdu, use `OfflineStudyCoach`.
4. Replies carry the actual source label. Only if no path can answer is an accessible error shown.

The small Qwen model is not assumed to do every Gemini task; deterministic processing covers language and low-memory cases.

## Backend (ASP.NET Core .NET 10)

`server/NeuroScriptProxy/` is a modular monolith:

- `Program.cs`: configuration, middleware, rate limiter, correlation ID, JSON options, explicit request-size checks, security headers, mapping of endpoints.
- `Endpoints/ChatEndpoints.cs`: `POST /api/v1/chat` validation and delegation.
- `Endpoints/LessonEndpoints.cs`: `POST /api/v1/lessons/generate`.
- `Endpoints/HealthEndpoints.cs`: `/health`, `/health/live`, `/health/ready`.
- `Security/ProxyGuard.cs`: API key check, install-ID/network rate-limit partitioning.
- `Http/ProblemResults.cs`: RFC 7807 errors.
- `Services/ChatService.cs`: Gemini chat with profile style instructions (no disability label in prompt), bounded retries, error mapping, timeouts.
- `Services/GeminiLessonGenerator.cs`: structured lesson generation, schema validation, citation range checks, and `SourceSupport` lexical check.
- `Services/SourceSupport.cs`: conservative guard requiring at least one shared content word between generated node/card text and its cited source lines. Not semantic grounding, not a confidence score.
- `Services/MockLessonGenerator.cs` and stubs: offline deterministic test mode.

The server stores nothing. Audit logs contain metadata only. Multi-instance rate limiting needs a shared store and is NOT TESTED.

## OCR and notes

PDF text and image text are extracted on-device (ML Kit OCR with pure Dart preprocessing in an isolate). The learner reviews/edits the transcript before it is attached to a chat message. No cloud OCR is used. OCR accuracy is NOT MEASURED YET.

## Accessibility architecture

Preferences are global and combinable with any profile. Reading ruler and focus mode are implemented on the chat screen. Reading ruler follows pointer position as a horizontal band; focus mode hides optional prompt affordances. Read-aloud uses device TTS with passage highlighting. Preferences are stored locally and never sent to the AI provider.

## Database and privacy

Chat history, attachments text and preferences remain in encrypted local SQLite. No accounts, ads or analytics. When online AI is configured, the latest message, short history and attached text are sent to that provider; the profile category name is not sent. The backend API key protects the proxy but is not user authentication.

## Known limits

- Physical-device verification of download flow, reading ruler, focus mode, keystore: NOT TESTED YET.
- iOS build: NOT TESTED (Windows host).
- Live Gemini/production deployment: NOT TESTED.
- Accessibility certification and learning outcomes: NOT MEASURED.
