# ADR-006: Chat-first app rebuild

Status: Accepted (December 2026). Amended by ADR-007 (Supabase Edge Functions approved as the cloud backend).

## Context

The earlier build centered on a study library with bundled seed lessons, concept maps and flashcards. Students asked for a chat assistant like common AI chat apps, built for dyslexia, ADHD and autism.

## Decision

- The app is rebuilt as a chat assistant with primary navigation Home, AI Chat, Study Library and Profile (0.8.0 adds the library and interactive tools back on top of chat).
- Chat sessions and messages are stored in the encrypted Drift database on the device (`ChatSessions`, `ChatMessages`). 0.8.0 adds `ownerId`, soft deletes, `account_profiles`, `notes` and `study_sets` (schema version 4).
- Students can attach a PDF or a photo. PDF text is extracted on device with `syncfusion_flutter_pdf`. Image text is read on device with Google ML Kit. Only the extracted text is saved with the message.
- Replies come from one of these sources: the Supabase Edge Function `ai-chat` (signed-in users, approved in ADR-007), direct Gemini with a personal key, on-device Qwen3 0.6B in English, or the on-device rule-based study coach. The source label is shown under each reply.
- The system prompt asks the assistant to break notes into fixed sections: Big picture, Key ideas, Step by step, Word help, Mind map, Check yourself, Flashcards and Exam focus. The app renders each heading as a small card and offers interactive study tools.
- Account sign-in and cloud sync (Supabase) are implemented in 0.8.0. The earlier ASP.NET Core proxy is archived (ADR-007) and no longer part of the active application.

## Consequences

- No fake or bundled study content ships with the app.
- Offline answers are limited to the student's own notes. Learning effects are NOT MEASURED YET.
