# ADR-006: Chat-first app rebuild

Status: Accepted (December 2026)

## Context

The earlier build centered on a study library with bundled seed lessons, concept maps and flashcards. Students asked for a chat assistant like common AI chat apps, built for dyslexia, ADHD and autism.

## Decision

- The app is rebuilt as a chat assistant. The first screen after onboarding is the chat history list.
- Chat sessions and messages are stored in the encrypted Drift database on the device (`ChatSessions`, `ChatMessages`, schema version 3). The old seed, note, lesson, flashcard and review tables and the bundled `assets/seed/*.json` sample lessons are removed.
- Students can attach a PDF or a photo. PDF text is extracted on device with `syncfusion_flutter_pdf`. Image text is read on device with Google ML Kit. Only the extracted text is saved with the message.
- Replies come from one of three sources: direct Gemini, the .NET proxy (`POST /api/v1/chat`), or an on-device rule-based study coach. The source label is shown under each reply.
- The system prompt asks the assistant to break notes into fixed sections: Big picture, Key ideas, Step by step, Word help, Mind map, Check yourself, Flashcards and Exam focus. The app renders each heading as a small card.
- Account sign-in and cloud sync (Supabase or Firebase) are future work. The Settings screen says this clearly.

## Consequences

- No fake or bundled study content ships with the app.
- Offline answers are limited to the student's own notes. Learning effects are NOT MEASURED YET.
