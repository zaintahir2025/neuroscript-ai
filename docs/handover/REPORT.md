# NeuroScript AI | Private Android build 4023

## Scope and user control

Students choose reading, attention and communication preferences. They can
correct the transcript, keep it on the device, review answers against source
lines, listen, dictate and choose when to revisit a card. Profile choices
and practice answers cannot diagnose a condition. Student outcomes are
NOT MEASURED YET.

## Delivery

The [manual](../STUDY_ASSISTANT.md) covers setup, consent and recovery.
The poster, slide deck and silent walkthrough in this folder illustrate a
practice session. Screens were captured in Flutter widget tests with simulated
responses. They are not a recording of a student or a live model session.

The Flutter client uses Drift, ML Kit, a bundled Qwen3 0.6B offline model and
a bundled MiniLM comparison model. Private build 4023 calls Gemini directly
from the phone and embeds a Gemini API key, so keep it within the test
household and never publish it. Proxy builds keep the Gemini key on the
server and embed only a proxy token. Replace any key pasted in chat or a
public place before wider testing. Loss of connectivity leads to the
installed offline model and then to local rules. A pending scan requires
fresh permission before a retry. Lexical support
checks can miss contradictions and reject valid paraphrases. Compare against
the original scan, including signs and numbers, before relying on study cards.

## Reproducible checks

- Run Flutter tests and the .NET solution tests. The stress checks use a mock
  provider, generated transcripts and synthetic scheduler records.
- On Windows set LLAMADART_NATIVE_LIB_DIR to the absolute build/native_assets/windows
  directory after the Flutter tests provision native assets. Prepend it to
  the process PATH. Supply the absolute verified GGUF file via QWEN_TEST_FILE
  to test/device_language_model_test.dart using a Dart define.
- For Android use integration_test/local_pipeline_test.dart on a test emulator.
  It typesets the two text fixtures in five sizes with varying margins and
  checks 50 recognitions. With ANDROID_QWEN=true, provide qwen-4014.gguf
  in app-specific external files. The test verifies the digest and uses the
  capacity check before local inference. This external file is test-only.
- To reproduce the Android diagnostics without a test runner, use
  `tool/local_device_check.dart` in a dedicated debug build. Give the app
  the same model fixture. For MiniLM, use `tool/meaning_device_check.dart`
  and put the pinned model in app-specific external files as
  `comparison-fixture.onnx`. Both scripts use synthetic data.
- Compare the [scenario checklist](device-matrix.csv) with observed behavior.
  Use Settings in a debug build for network and limit injection. Release
  builds exclude these controls. Use a controlled low-memory test device.
  Preserve timestamps, device details and anonymized observations.
- For a distribution build set NEUROSCRIPT_RELEASE_STORE to an absolute path
  and provide NEUROSCRIPT_STORE_PASSWORD, NEUROSCRIPT_KEY_ALIAS and
  NEUROSCRIPT_KEY_PASSWORD outside the repository. Back up the key securely.
  A different signer cannot update existing private installations.
  Distribution signing is NOT TESTED YET.

## Accessibility and acceptance protocol

Obtain institutional approval and informed consent or assent as appropriate
before recruiting participants. Offer breaks, accessible instructions and
withdrawal. Use synthetic study material and anonymous session IDs. Do not
collect diagnostic histories or recordings by default.

1. With TalkBack or VoiceOver, navigate from Library to a lesson at large text
   size. Check focus order, labels, announcements, back navigation and reading controls.
2. Edit an OCR error, decline sharing, open the saved scan and create a local
   lesson. Ask a follow-up, choose Simplify, try a hint and rate recall.
3. Repeat with consent online. Interrupt connectivity and confirm that a retry
   requires a fresh decision. Record task completion, help requested, breaks
   and navigation barriers. Stop if the student wishes.
4. Use an approved accessible System Usability Scale form. For ten complete
   1–5 responses sum odd-item responses minus one and five minus each even
   response. Multiply by 2.5. Record missing answers separately. Do not
   impute scores. Report participant count and uncertainty with any summary.
5. Maintain a change register with anonymous finding, severity, proposed
   adjustment, implemented revision and retest outcome. No participant
   feedback or SUS scores have been collected here.

Use a private copy of [the numeric template](usability-responses.csv) after approval.
Keep completed files outside the repository. Run
`dart tool/usability_summary.dart <path-to-copy>` to count complete and excluded
rows and calculate the mean SUS. Use the [change register](change-register.csv)
to record issues and retest results without identifying students. Empty forms
are deliberate. No student data was collected.

## Meaning comparison and validation

The optional Android feature uses [all-MiniLM-L6-v2](https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2/tree/1110a243fdf4706b3f48f1d95db1a4f5529b4d41)
under Apache 2.0. The English vocabulary comes from the same revision.
ONNX Runtime Android 1.22.0 performs the comparison in a background task
and frees the session after each requested pair. The model is bundled in the
APK and copied into private storage on first use. No extra model loads for
hints or exact answer matches.

The local lexical filter remains conservative. Run dart tool/evaluate_grounding.dart
for the synthetic threshold sweep. Manual review remains important for
paraphrases, mathematical symbols and contradictions. The checklist records
planned scenarios only.

## Test results and scope

The final review on 2026-12-28 ran the project checks on the build 4023
worktree: `dart format` changed 0 files, `flutter analyze` found no issues,
`flutter test` passed 168 tests, and `dotnet build` / `dotnet test` succeeded
with 32 passed and 1 skipped live Gemini test. Log:
[20261228-final-review.txt](../evidence/20261228-final-review.txt). A short
brief for presentation is in [PRESENTATION.md](../PRESENTATION.md).

[Host logs](../evidence/20261222-203548-build-4014.txt) record a live Gemini
journey from synthetic notes to four cards, four nodes and four review items.
The mock backend completed 50 concurrent requests. Qwen initially echoed a
question and missed an exact answer. After the fixes the host check passed.

[Android logs](../evidence/20261222-android-4015.txt) record an Android 14
x86_64 emulator run. The standalone Qwen diagnostic returned a cited answer,
two cards and two topics. Loading and both tasks took 337.7 seconds in that
debug run. Process RSS at the end was about 1.01 GB. A separate MiniLM
diagnostic ranked identical, related and unrelated phrases in that order.
The model files were preloaded for testing. The first-start copy of the
bundled models on a physical phone is NOT TESTED YET.

All 50 ML Kit runs completed on generated pages using two repeated texts.
The mean page character error rate was 0.07132% and the mean word error
rate was 0.71303%. Twelve runs had a character error. The final private APK
opened onboarding and profile selection after an Android System UI timeout.
Tests used separate diagnostic entry points for inference and recognition.
The complete camera-to-study flow on physical hardware is NOT TESTED YET.

## Evidence limits

See the timestamped [evidence directory](../evidence/) and [roadmap](../ROADMAP.md).
The physical Android and iOS matrix, handwriting evaluation, screen-reader
passes and user sessions are NOT TESTED YET. Human-reviewed factual accuracy,
therapeutic benefit and representative battery consumption are NOT MEASURED YET.
