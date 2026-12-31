# Repository Integration Report

Date: 2026-12-31. Scope: inspection of the listed open-source repositories and selective improvements to the existing Flutter + Supabase NeuroScript AI worktree (approved backend, ADR-007). The .NET source-support file mentioned below is archived in branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0` and is not part of `main`. No reference repository code or assets were copied. License metadata was checked with the GitHub API; repositories with no verified license were used only for general ideas.

## 1. Summary of selected changes

| Area | Change | Inspired by (reference only) |
|---|---|---|
| General learner preset | Added `ProfileType.general` with neutral palette and style, so a learner can use the app without selecting a disability category. | Tamkeen, LearnAbility, UDL principles |
| Reading preferences | Added saved line spacing, letter spacing, reading ruler and focus mode; all combine freely with any profile. | Beyond Words, ReadAble, Ignite |
| Reading ruler | Movable horizontal highlight band over the chat reply area, toggled from chat and Settings. | Beyond Words, ReadAble |
| Focus mode | Hides extra quick prompts and suggestion cards while studying; optional and user-controlled. | Ignite, FocusFlow |
| Inclusive language | Updated onboarding, About, prompts and docs from "students with dyslexia, ADHD or autism" to learners with different learning needs at school, college and university. | NeuroBuddy, Kolibri, UDL |
| Source support guard | Added conservative lexical check in Gemini lesson validation (archived with the .NET branch); the client keeps its lexical grounding check and deterministic reply parsing. | nano-NotebookLM, LearnAbility, StudyBuddy |
| Privacy of prompts | Removed disability category name from cloud prompts; only the chosen study-style instruction and language code are sent (Edge Function `ai-chat` and direct Gemini path). | Privacy requirement; LocalMind/Edge Gallery config separation |

## 2. Per-repository evaluation

| Repository | Relevance | License status | Components evaluated | Features selected | Integration method | Reasons selected or rejected | Affected files | Testing evidence | Remaining limitations |
|---|---|---|---|---|---|---|---|---|---|
| LearnAbility | High: accessible personalized learning | No license file | Learning flow, accessible lesson UI, AI content | General profile concept, source-grounding idea | Design/architecture reference only | Useful concepts; code not reusable due to unverified license | `lib/core/models/profile_type.dart`, docs | `flutter test`, `flutter analyze` | No code reuse; full adaptive workflow not implemented |
| LearnAbility-backend | Medium: RAG backend | No license file (README badge GPLv3) | Retrieval, grounded generation | Lexical source-support idea | Algorithm reimplemented in C#; now archived in Git branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0` | No verified license; old .NET backend archived | `docs/evidence/` history | Historical `dotnet test` 89 passed (archived branch) | Not full RAG/vector retrieval; not part of active `main` |
| Tamkeen | High: accessible learning UI | No license file | Preferences, navigation, focus design | General profile default, predictable preferences | Design reference only | No license verification; no code copied | Settings/onboarding | Analyze/tests | No visual device review |
| Beyond Words | High: reading accessibility | No license file | Reading ruler, typography settings | Reading ruler, line/letter spacing | Independent implementation | Directly addresses dyslexia reading comfort; code not reused | `providers.dart`, `chat_screen.dart`, `study_message.dart`, `settings_screen.dart` | New widget/model tests | No claim of learning outcome; no physical device view |
| NeuroBuddy | Medium: routines, sensory-friendly UI | MIT | Visual schedules, calm UI | Inclusive wording, calm options | Reference only | Relevant, but schedule feature not needed for chat scope | Onboarding/About text | Analyze/tests | No visual schedule added |
| ReadAble | High: OCR reading aid | Apache-2.0 | Line focus, speech, simplification | Reading ruler/focus idea | Independent implementation | Fits reading comfort; no code copied | Reading/focus widgets | New tests | No original-vs-simplified comparison UI added |
| AutismApps | Low-medium | No license file | Visual supports | Predictable layout already present | Reference only | Broad AAC scope outside approved project purpose | None | N/A | No communication board added |
| Kolibri | Medium: offline-first education | MIT | Offline architecture | Offline-first wording and docs | Reference only | Existing offline fallback preserved | Docs | Docs review | No content library/import added |
| Ignite | High: minimal ADHD focus UI | Apache-2.0 | Task focus, minimal UI | Focus mode toggle | Independent implementation | Small, low-complexity value; no timers/pressure | `providers.dart`, `chat_screen.dart`, `settings_screen.dart` | New tests | No task manager or streak system |
| FocusFlow | Medium | No license file | Focus sessions/timers | Focus mode idea only | Design reference only | Avoid mandatory timers and pressure; no code reused | None | N/A | Visual timer not added |
| BioRead | Low-medium | No license file | Reading interface | Contrast/spacing ideas already covered | Reference only | Equivalent controls already implemented | None | N/A | — |
| ClearView | Low-medium | No license file | Accessible reading | High contrast existing | Reference only | Duplicate of existing high-contrast setting | None | N/A | — |
| Agenda Visiva | Low | NOASSERTION | Visual schedule | — | Rejected | Outside current chat scope and unverified license | None | N/A | — |
| PictoTap | Low | NOASSERTION | Picture support | — | Rejected | Outside educational chat scope; license unverified | None | N/A | — |
| Cboard | Low | GPL-3.0 | AAC communication | — | Rejected | Out of scope; copyleft code not incorporated | None | N/A | — |
| LocalMind | High: local model management | MIT | Downloads, provider abstraction, memory | Reviewed existing download/integrity/memory gates | Architecture reference only | Existing `LocalLlm` already has size/SHA-256 checks, single job, memory gate; no rewrite needed | Docs only | Existing code review; `flutter test` | On-device download flow still not tested end-to-end on a suitable phone |
| llamadart | High: existing runtime | MIT | Local inference lifecycle/streaming | Kept pinned `0.13.2` | Existing dependency | Compatible; no version change or copy | `pubspec.yaml` unchanged dependency | `flutter analyze`/tests | Physical-device Qwen inference not re-tested here |
| nano-NotebookLM | High: grounded study assistant | Apache-2.0 | Citations, retrieval, validation | Conservative lexical source-support guard | Adapted idea in C# | Lightweight, offline-friendly, no vector DB added | `SourceSupport.cs`, `GeminiLessonGenerator.cs`, tests | `dotnet test` 89 passed | Lexical check is not semantic grounding |
| StudyBuddy | Medium | MIT | Chat, document workflows | Grounding validation idea | Reference only | Core chat/attachments already exist | None | N/A | — |
| Google AI Edge Gallery | Medium: mobile inference | Apache-2.0 | Model lifecycle/resources | Reviewed existing memory gate/deadline | Reference only | No additional model manager needed | Docs only | Code review | Thermal monitoring not measured |
| Dart-FSRS | Low in current worktree | MIT | Spaced repetition | — | Rejected for now | Current chat-only app has no scheduler; replacing absent algorithm not justified | None | N/A | If flashcards return, evaluate later |

## 3. Features rejected and why

- **AAC boards / pictogram communication (Cboard, PictoTap, AutismApps, Agenda Visiva):** outside the approved educational chat scope; no evidence of need in current app; two have unverified licenses.
- **Task manager/streak system (Ignite, FocusFlow):** risk of pressure-based motivation; focus mode covers the immediate attention need without gamification.
- **Visual schedules, parent/teacher dashboards:** no approved requirement and privacy risk; not implemented.
- **Vector database / hosted RAG:** unnecessary infrastructure for current notes sizes; lexical source support fits mobile/stateless backend.
- **Dart-FSRS replacement:** existing worktree has no scheduler to replace; avoid adding unused dependencies.
- **Copyleft or unlicensed code from Cboard/AutismApps/LearnAbility/Tamkeen/Beyond Words:** not copied; ideas independently implemented only where needed.

## 4. Original functionality implemented in this task

1. `ProfileType.general` preset with neutral palette/theme, selectable in onboarding and settings; default for new onboarding is general.
2. Extended `AccessibilityPreferences`: line height 1.3–2.0, letter spacing 0–2.0, reading ruler, focus mode; persisted with backward-compatible JSON keys.
3. Reading ruler overlay and quick toggle in chat; line/letter spacing applied to rendered replies.
4. Focus mode hides quick action chips and empty-state suggestions.
5. Settings UI sliders/switches for all new preferences; sample text preview reflects spacing.
6. Inclusive wording in onboarding, settings/about, AI prompts and backend chat prompt; removed disability label from backend prompt text (only style instructions are sent).
7. Backend `SourceSupport` lexical guard and integration into Gemini lesson validation; new tests.

## 5. Verification status

- Historical round: Flutter tests 34 passed; archived .NET backend tests 89 passed, 1 skipped (live Gemini).
- Current 0.8.0 state: `flutter analyze --no-pub` clean; 54 Flutter tests passed; Edge Function `ai-chat` source and migrations 0002/0003 added; see `docs/TESTING_REPORT.md` and `docs/EVALUATION.md`.
- Physical-device UI/visual review of new reading ruler/focus mode: **NOT TESTED YET**.
- Accessibility conformance certification: **NOT MEASURED**; no claim of WCAG compliance.
- Learning outcomes: **NOT MEASURED**.
