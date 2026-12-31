# Historical presentation snapshot (build 4023)

> Superseded by 0.8.0 docs. See FINAL_IMPLEMENTATION_REPORT.md, README.md, ARCHITECTURE.md and TESTING_REPORT.md.

## Presentation Brief — NeuroScript AI

**Project:** NeuroScript AI: Privacy-First Study Application for Neurodivergent Learners
**Team:** Zain Tahir (23-CS-115), Ujala Sahar (23-CS-135) · Supervisor: Mr. Awais Mehmood
**Course:** CS-400 Final Year Project (2026–2027), UET Taxila
**Build covered here:** private Android APK build 4023, version 0.4.13 (ARM64 only)

This page is a short, evidence-backed summary for a demo or viva. It does not
claim measured learning benefit, handwriting accuracy, or physical-device
results. Those items are listed under "Limits" below.

## What the app is

A mobile study assistant for university students with dyslexia, ADHD or autism.
The three profiles are optional presentation presets, not diagnoses. The app
covers four study steps:

1. **Capture and correct** — take or pick a note photo, preprocess it in a Dart
   isolate, run on-device Google ML Kit text recognition, edit lines and save
   the transcript locally in an encrypted Drift database.
2. **Study offline** — three bundled study units with flashcards, concept maps
   and five-box Leitner spaced review.
3. **Ask the study assistant** — a chat-style tutor with cited note lines,
   plain-words / small-steps / literal styles, English, Urdu or Roman Urdu
   replies for Gemini, read-aloud and voice dictation.
4. **Work without internet** — a Qwen3 0.6B model and a MiniLM comparison model
   are bundled in the APK and copied to private storage on first start. They
   create short practice sets, answer follow-ups and give an advisory meaning
   comparison on the phone.

## The demo build

| Item | Value |
| --- | --- |
| File | `apk/NeuroScript.apk` (gitignored; send to the phone as a WhatsApp document) |
| Version | 0.4.13, versionCode 4023 |
| Size / package | 459,674,125 bytes · `ai.neuroscript.app` |
| SHA-256 | `d7c47fbba55cdd9a192f14ed79d6157661b4962e0808f9a4063f1c0410448420` |
| Signing | Android debug key; signature verified with `apksigner` |
| Online AI | Direct Gemini call from the phone (model `gemini-3.1-flash-lite`); no laptop or proxy needed |
| Offline AI | Qwen3 0.6B Instruct Q4_K_M (396,705,472 bytes) + MiniLM MiniLM-L6-v2 QInt8 (23,026,053 bytes), both inside the APK |
| Rebuild | `tool/phone-direct.ps1` (reads `server/.env`, writes `apk/NeuroScript.apk`) |

The APK contains a Gemini API key. Keep it private. Restrict the key to package
`ai.neuroscript.app` in Google Cloud, or use a low-quota test key.

## Five-minute demo flow

Use synthetic notes for the demo. Never show real student notes.

1. **Start** — splash → choose a profile preset → Home (Library) shows today's
   plan with the tutor avatar, a chat-style "Ask your study assistant
   anything…" bar, study units and the bottom navigation.
2. **Offline study** — open a bundled study unit → preview → flip flashcards in
   Review → open the concept map.
3. **Capture** — Scan Note → choose a page → see the cleaned page → editable
   numbered transcript → save. (Gallery on a phone; camera permission on a phone.)
4. **Online AI** — open a saved scan or transcript → accept the sharing prompt →
   create cards with Gemini. Accepted cards show the Verified badge; removed
   items appear in a short dialog. Then open **Study assistant** and ask a
   follow-up; expand "Check the notes" to show the cited transcript lines.
5. **Chat look** — greeting bubble, quick prompt buttons, tutor replies on the
   left with the avatar, your messages on the right, rounded composer with
   send, read-aloud and mic buttons. Try **Practise** for one-question-at-a-time
   practice with Hint, Show answer and a self-rated review update.
6. **Offline AI** — turn on airplane mode. Open a saved scan → **Create with
   offline AI**, or ask again in the Study assistant. Settings → Offline AI
   shows **Model installed** and a **Test offline AI** button, with no download.
7. **Accessibility and privacy** — Settings shows text size (80–200%), high
   contrast, reduced motion, profile change, privacy page and Delete All Data.
   The local database uses sqlite3mc in SQLCipher-compatible mode.

## What is tested

Latest run on 2026-12-28 on the build 4023 worktree (log:
`docs/evidence/20261228-final-review.txt`):

- `dart format --output=none --set-exit-if-changed lib test`: 86 files, 0 changed.
- `flutter analyze --no-pub`: No issues found.
- `flutter test --no-pub`: 168 tests passed. Suites cover database encryption
  fail-closed, migrations, cascades, seed contracts, OCR pipeline with fake
  recognizers, proxy client, Gemini direct client, grounding validator,
  text comparison, study assistant consent and fallback, narrow-screen and large-text
  layouts, WCAG contrast pairs and journey flows.
- `dotnet build server/NeuroScriptProxy/NeuroScriptProxy.sln`: succeeded, 0 warnings.
- `dotnet test --no-build`: 32 passed, 1 skipped (live Gemini test needs
  credentials), 0 failed.
- Release APK build 4023: `tool/phone-direct.ps1` exited 0; contents checked
  for both bundled model files, version code 4023, signature valid.

Earlier evidence: host tests and emulator logs in `docs/evidence/`, including
builds 4014, 4015, 4018–4023. The real Gemini key inside the APK is checked at
build time by the build script; on-phone live calls are NOT TESTED YET.

## Limits — say these clearly

- No physical Android phone was connected for this work. Install/update on a phone,
  first-start copy of the bundled models, real camera OCR, offline inference speed
  and the chat bubble look on a phone are **NOT TESTED YET**.
- Handwriting recognition accuracy (CER/WER) on real notes is **NOT MEASURED YET**.
  Only the CER/WER helper math and synthetic emulator runs exist.
- The grounding validator v1 thresholds are **NOT CALIBRATED YET**; it checks word
  overlap and numbers, formulas and names, not truth. The MiniLM comparison is
  advisory only. Model accuracy is **NOT MEASURED YET**.
- Student evaluation, SUS scores and the change register are **NOT COLLECTED**;
  educational or clinical benefit is **NOT MEASURED YET**.
- iOS builds, physical screen-reader checks, release signing (the APK uses the
  debug key) and a hosted proxy deployment are **NOT DONE / NOT TESTED YET**.
- Build 4023 is a private debug-key build that embeds a Gemini API key. It is
  not a public distribution package.

## Likely viva questions

| Question | Short answer |
| --- | --- |
| Is your data private? | Notes, transcripts, DB and keys stay on the phone; the database is encrypted with sqlite3mc and the key is in platform secure storage. Text goes to Gemini only after the student accepts a sharing prompt. Speech uses the device speech service, which may use the network. |
| Does the AI always work? | Online: Gemini direct in this build. If the request fails or takes over eight seconds, the installed Qwen3 model handles questions, hints and practice checks; failed lesson creation falls back to Qwen3 and then local rules. |
| How do you stop wrong AI answers from being saved? | The server and client check response shape and citation line bounds. The on-device grounding validator v1 checks word overlap, numbers, formulas and names against cited lines plus one neighbour; rejected cards are not saved and appear in a dialog. It is not proof of truth. |
| Why two models? | Qwen3 generates text offline; MiniLM gives an optional meaning-similarity comparison for the understanding check. Both are bundled, so users do not download anything. |
| What is not finished? | Physical-device testing, calibration of thresholds, student evaluation, iOS, release signing and hosted deployment. |
| What is the stack? | Flutter (Dart), Riverpod, GoRouter, Drift + sqlite3mc, ML Kit OCR, ASP.NET Core .NET 10 proxy, Gemini API, llamadart (Qwen3 0.6B), ONNX Runtime Android (MiniLM). |

## Where things are

- `lib/` — Flutter app: `core/` theme, routing, widgets; `data/` Drift; `features/` screens; `services/` OCR, Gemini client, proxy client, offline tutor, grounding validator, meaning.
- `server/NeuroScriptProxy/` — ASP.NET Core API (mock and Gemini providers).
- `test/`, `server/NeuroScriptProxy.Tests/` — automated tests.
- `docs/STUDY_ASSISTANT.md` — phone setup and user manual.
- `docs/handover/` — report, poster, slides, demo video, acceptance templates.
- `docs/evidence/` — dated run and build logs.
- `docs/EVALUATION.md`, `docs/DEVICE_VERIFICATION_MATRIX.md`, `docs/ROADMAP.md` — traceability and open items.
- `docs/ARCHITECTURE.md`, `docs/API.md`, `docs/DATA_MODEL.md`, `docs/PRIVACY_AND_SECURITY.md`, `docs/TECH_STACK.md` — engineering reference.
