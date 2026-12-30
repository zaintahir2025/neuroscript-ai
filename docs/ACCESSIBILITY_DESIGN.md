# Accessibility and Learner Preferences

Date: 2026-12-31.

NeuroScript AI is an inclusive study assistant for students with different learning needs at school, college, university and other learning settings. The initial focus areas are ADHD, autism and dyslexia. The app is not a diagnostic, treatment or clinical assessment tool. Presets are optional interface preferences, not diagnoses. Effects on reading, attention, sensory comfort or learning are **NOT MEASURED YET**.

## Current profile presets

| Profile | Presentation starting point |
|---|---|
| General learner | Neutral calm teal/earth palette; Atkinson Hyperlegible; balanced line height 1.5 and letter spacing 0.2; clear, adaptable answer style |
| ADHD | Indigo/ochre palette; line height 1.45 and letter spacing 0.1; short-chunk answer style |
| Dyslexia | Warm cream, slate blue/teal; line height 1.6 and letter spacing 0.4; short sentences and word help |
| Autism | Muted teal/pale neutral; line height 1.5 and letter spacing 0.2; literal language, cause and effect |

All profiles use the bundled Atkinson Hyperlegible font. The onboarding default is **General learner**; learners can pick any preset or change it in Settings.

## Independent accessibility preferences

These settings are stored with the profile in `themeSettings` and combine freely with any profile:

- **Text size:** 100% to 200%, with sample preview.
- **Line spacing:** 1.3 to 2.0, applied to rendered assistant replies.
- **Letter spacing:** 0 to 2.0, applied to rendered assistant replies.
- **Reading ruler:** movable horizontal highlight band over the chat reply area. Toggle in Settings or from the chat app bar.
- **Focus mode:** hides quick action chips and empty-state prompt cards during study. User-controlled; no timers, streaks or pressure.
- **Stronger outlines (high contrast):** strengthens card/button outlines.
- **Reduce motion:** passed to Flutter's animation settings; typing indicator stops animating.
- **Reply language:** English, Roman Urdu or Urdu.
- **Read aloud:** device text-to-speech with current-passage highlighting and adjustable speech speed.

Settings are saved in encrypted local storage via the profile row; old saved settings load with safe defaults.

## Current implementation boundaries

- Text scaling is clamped with `MediaQuery.textScaler` in `lib/main.dart`; layout at 2.0x and narrow screens is covered by tests only where present.
- Focus mode and reading ruler are implemented for the chat screen, the app's current primary learning surface.
- No visual schedule, AAC board, parent/teacher dashboard or timer is implemented; these were rejected for scope/privacy reasons.
- No claim of WCAG conformance, screen-reader completeness or student benefit is made. Physical-device testing with assistive technologies is **NOT TESTED YET**.
- AI answers are described as coming from the actual source label; content accuracy is not verified semantically.
