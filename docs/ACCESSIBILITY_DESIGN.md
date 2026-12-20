# Accessibility and Learner Profiles

NeuroScript AI is a learning assistant for university students with dyslexia, ADHD, or autism. The initial project scope focuses on these three groups; support for additional disabilities is future scope. It includes profile-based presentation presets and general display controls. This document describes the current implementation, not a claim that the app meets every learner's needs.

The app is not a diagnostic, treatment, or clinical assessment tool. A selected profile is an interface preference; it does not establish a diagnosis or predict an individual student's needs. No formal evaluation with students or accessibility professionals is documented in this repository. Effects on reading, attention, sensory comfort, or learning are NOT MEASURED YET.

## Current profile presets

Students can choose among three profiles. Each profile changes the app theme and the default review queue limit. These presets are starting points, not universal descriptions of people with a diagnosis or condition.

| Profile | Current presentation settings | Current review queue limit |
| --- | --- | --- |
| ADHD | Indigo and ochre palette; Roboto text theme; line-height 1.3 and letter spacing 0.1 | Five cards by default |
| Dyslexia | Warm cream background, slate blue and teal accents; Segoe UI text theme; line-height 1.6 and letter spacing 0.6 | Ten cards by default |
| Autism | Muted teal and pale neutral palette; Roboto text theme; line-height 1.4 and letter spacing 0.2 | Ten cards by default |

The palette values are defined in `lib/core/theme/app_palettes.dart`, and profile themes are built in `lib/core/theme/app_theme.dart`. Review limits are applied in `lib/services/leitner_scheduler.dart`. Values describe software settings only; they do not show that a color, font, spacing value, or queue size benefits a student.

## General display controls

The Settings screen provides:

- Text scaling from 80% to 200% with a sample preview.
- A high-contrast option that strengthens selected outlines and card borders.
- A reduced-motion option that is passed to Flutter's animation settings.
- The ability to change the selected profile.

The project includes automated checks for selected color-pair contrast calculations and layout behavior at text scales. See `test/theme_wcag_test.dart`, `test/golden_test.dart`, and [TESTING.md](TESTING.md) for their scope. These checks do not amount to a full WCAG conformance audit, a screen-reader audit, or evaluation with students. Physical-device and assistive-technology checks are NOT TESTED YET.

## Design and evaluation principles

- Treat color, spacing, motion, and review limits as adjustable design choices, not medical interventions.
- Avoid assuming that all students in a group prefer the same presentation.
- Keep preferences changeable and make core study functions available across profiles.
- Check keyboard-independent touch use, text scaling, contrast, screen-reader semantics, and reduced motion on Android and iOS.
- In future student evaluation, obtain appropriate consent, use a reviewed protocol, and report methods and results accurately. Do not describe the presets as effective unless the evidence supports that claim.

The current evidence boundary is summarized in [EVALUATION.md](EVALUATION.md) and [DEVICE_VERIFICATION_MATRIX.md](DEVICE_VERIFICATION_MATRIX.md).
