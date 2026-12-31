# Accessibility Design

Date: 2026-12-31. Version 0.8.0.

## Design choices

- Bundled Atkinson Hyperlegible font across all profiles.
- Four optional presentation presets (General, ADHD, Dyslexia, Autism) plus independent controls: text size 100–200%, line spacing 1.3–2.0, letter spacing 0–2.0, reading ruler, focus mode, high contrast, reduced motion, reply language (English, Roman Urdu, Urdu).
- Primary navigation (Home, Chat, Library, Profile) uses a clamped label scale and never hides at large text sizes; page content still scales up to 200%.
- Every primary action has a text label and icon; tooltips exist for icon-only buttons.
- Flashcards do not reveal answers before "Show answer". Quizzes do not show model answers before an attempt.
- Mind maps have a visual tree plus a linear "Outline" view for screen readers and sequential reading.
- Quiz score is self-checked ("I got it right" / "Not yet"), never presented as an automated grade.
- Empty states guide the next action. Errors use simple words and say what to try.
- Gentle animations only (typing dots); reduced motion stops them.
- Read-aloud uses explicit buttons on replies, notes, flashcards and mind maps. One reader speaks at a time.
- Dictation needs consent, shows a listening state and leaves text editable before sending.

## Automated checks

- `test/app_shell_test.dart`: four navigation destinations visible at 200% text scale.
- `test/inclusive_preferences_test.dart`: preference JSON round-trip and clamping; study message applies line and letter spacing.
- `test/study_players_test.dart`: answer gating, quiz flow, mind map outline.

## NOT MEASURED YET

Full WCAG 2.2 AA audit, contrast measurement of all new screens, screen-reader walkthrough (TalkBack/VoiceOver), physical-device large-text visual review, target-size verification on a device, and student usability testing. Do not claim formal conformance.
