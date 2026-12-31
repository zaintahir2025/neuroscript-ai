# Third-Party Notices

Date: 2026-12-31. Metadata was read from the GitHub API and repository README files. Commit values are the latest commit observed at inspection time (short SHA). No source code or assets from the reference repositories below were copied into NeuroScript AI. They were used only to study ideas, workflows and accessibility patterns. NeuroScript AI's implementation is original.

## Reference repositories (ideas and design references only)

| Repository | Author / org | License (GitHub metadata) | Inspected commit | Use in NeuroScript AI |
|---|---|---|---|---|
| [LearnAbility](https://github.com/0xteamCookie/LearnAbility) | 0xteamCookie | No license file identified | `18ac331` | Reference: personalized learning workflow, accessible lesson presentation, adaptive content ideas. No code reused. |
| [LearnAbility-backend](https://github.com/0xteamCookie/LearnAbility-backend) | 0xteamCookie | No license file identified; README badge mentions GPLv3. Treated as unverified for reuse. | `f8556cd` | Reference: retrieval/backend ideas only. No code reused. |
| [Tamkeen](https://github.com/Tamkeen-graduation-project/Tamkeen-mobile_app) | Tamkeen graduation project | No license file identified | `0eac7e0` | Reference: accessibility preferences, predictable navigation, focus-friendly quiz design. No code or assets reused. |
| [Beyond Words](https://github.com/Naveenp7/beyond_words) | Naveenp7 | No license file identified | `afe959e` | Reference: reading ruler, typography settings, sentence-focus ideas. Independently reimplemented reading ruler and spacing preferences in NeuroScript AI. No code/assets reused. |
| [NeuroBuddy](https://github.com/Dedewis/NeuroBuddy) | Dedewis | MIT | `e1d1bdf` | Reference: visual routines and sensory-friendly design concepts. No code reused. |
| [ReadAble](https://github.com/nazarli-shabnam/ReadAble) | nazarli-shabnam | Apache-2.0 | `d8b4a47` | Reference: OCR reading aid, line focus, original/simplified text ideas, speech controls. No code reused. |
| [AutismApps](https://github.com/yeager/autismapps) | yeager | No license file identified | `430a43d` | Reference: visual supports, multimodal instructions, predictable structure. No code/assets reused. |
| [Kolibri](https://github.com/learningequality/kolibri) | Learning Equality | MIT | `2995987` | Reference: offline-first educational architecture and accessible learner workflows. No code reused. |
| [Ignite](https://github.com/malinfossum/ignite) | malinfossum | Apache-2.0 | `cdffb0a` | Reference: minimal, local-first, ADHD-friendly task UI. No code reused. |
| [FocusFlow](https://github.com/Raneshsharma/FocusFlow) | Raneshsharma | No license file identified | `d399e90` | Reference: focus-session and routine ideas. No code reused. |
| [BioRead](https://github.com/raymondkneipp/bio-read) | raymondkneipp | No license file identified | `7dccfe3` | Reference: reading accessibility ideas. No code reused. |
| [ClearView](https://github.com/Nibras-10/Clearview) | Nibras-10 | No license file identified | `748b25c` | Reference: accessible reading/contrast ideas. No code reused. |
| [Agenda Visiva](https://github.com/dadebertolino/Agenda-Visiva) | dadebertolino | NOASSERTION (no verified reuse license) | `8a4ed79` | Reference: visual schedule ideas. No code reused. |
| [PictoTap](https://github.com/Endika/pictotap) | Endika | NOASSERTION (no verified reuse license) | `69cf83a` | Reference: visual/picture support ideas. No code reused. |
| [Cboard](https://github.com/cboard-org/cboard) | Cboard | GPL-3.0 | `9855c63` | Reference only (communication support concepts). GPL code not incorporated. |
| [LocalMind](https://github.com/abdulmominsakib/localmind) | abdulmominsakib | MIT | `89df443` | Reference: local model management, downloads, provider abstraction, memory gates. NeuroScript AI already had download/size/SHA-256 checks and memory gates; docs/architecture reviewed, no code copied. |
| [llamadart](https://github.com/leehack/llamadart) | leehack | MIT | `13bdde9` | Existing runtime dependency in `pubspec.yaml` (`llamadart 0.13.2`), used for on-device Qwen inference. No source copied into this project. |
| [nano-NotebookLM](https://github.com/ArthurYangX/nano-NotebookLM) | ArthurYangX | Apache-2.0 | `ed968a7` | Reference: source citations, grounded answering, document retrieval. Idea adapted earlier as a lexical source-support guard (archived with the .NET branch; not part of active `main`). |
| [StudyBuddy](https://github.com/DarrenSuw/study-helper) | DarrenSuw | MIT | `dccc7d2` | Reference: Flutter AI chat, document processing and flashcards. No code reused. |
| [Google AI Edge Gallery](https://github.com/google-ai-edge/gallery) | Google AI Edge | Apache-2.0 | `8f9a716` | Reference: on-device model lifecycle and device resource management. No code reused. |
| [Dart-FSRS](https://github.com/open-spaced-repetition/dart-fsrs) | Open Spaced Repetition | MIT | `cd3df9c` | Evaluated for spaced repetition; not integrated. The current worktree chat app has no scheduler, so replacing it was not justified. No code reused. |

## Existing third-party dependencies

NeuroScript AI uses the packages already declared in `pubspec.yaml` (Flutter, Riverpod, GoRouter, Drift, sqlite3/sqlite3mc, flutter_secure_storage, supabase_flutter, http, image_picker, file_selector, syncfusion_flutter_pdf, google_mlkit_text_recognition, speech_to_text, flutter_tts, llamadart, etc.) plus the Supabase Edge Function runtime import `jsr:@supabase/supabase-js@2` (MIT). Their own licenses and notices apply. No new third-party code was added by this change beyond existing dependencies and the Supabase client library.

## Required attribution

No third-party source code, images or branding are included from the evaluated reference repositories. The concepts independently implemented (reading ruler, spacing controls, focus mode, general learner preset, lexical source-support check) are attributed here to the reference projects that inspired them, without claiming their endorsement.
