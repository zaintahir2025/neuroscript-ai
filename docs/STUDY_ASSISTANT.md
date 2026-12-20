# NeuroScript study assistant • Android build 4011

## Phone setup from scratch

1. Keep an existing installation and its data. Send the private file `apk/NeuroScript-Gemini-WiFi.apk` to yourself as a WhatsApp document. Open it and choose Update, or Install on a new phone. If Android asks, limit installation permission to the source you used and turn it off afterwards. Do not uninstall to work around a signature or database error.
2. On first use, choose a presentation preset. You can use any support with any preset. In Settings, try text size, high contrast and reduced motion. These choices are preferences, not diagnoses.
3. Open a bundled lesson from Library or use Scan Note, correct the OCR text and create a lesson. For a private scan, choose Keep private, then open Saved scans and choose Open or make offline study cards. New offline cards and their map use local rules. Already saved lessons reopen.
4. Open Study assistant. The style control offers Plain words, Small steps and Literal. Choose English, Urdu, Roman Urdu or Auto for new Gemini replies. The speaker opens read-aloud with pause, resume and speed controls. The mic requests permission when tapped. Check the transcript before sending. The phone needs a compatible installed voice and speech recognition service. Its voice typing may send audio to a speech provider. Use typing if you want to avoid that.
5. For Gemini keep the laptop awake, connected to the internet and on the same trusted Wi-Fi as the phone. The local proxy must be running at the address included in this build. Accept the sharing prompt only for material you are comfortable sending. Try a follow-up and expand Check the notes. A citation points to the transcript. It does not guarantee correctness.
6. Choose Practise. Answer one question at a time. Hint points to a note line. Show answer reveals the saved answer. Mark Revisit sooner or I understand to update the local spaced review schedule. The AI cannot change it on your behalf. Use the pause button for a break. After a round, choose an optional adjustment for the next round. No timer, diagnosis or disability score is used.

## Optional offline model on Android

1. Use a 64-bit Android phone reporting at least 4 GB of physical memory and at least 1.1 GB currently available. Free at least 650 MB of internal storage, connect unmetered Wi-Fi, and charge to 20% or plug in. A thermal check runs on Android 10 and later. The OS may report less memory than the advertised size.
2. Open a lesson, then Study assistant. Tap the download icon beside the break button. Choose Download on Wi-Fi. Keep the dialog open until verification completes. Pause and resume are available. A server that ignores byte ranges restarts the file.
3. The app downloads the [official Qwen2.5 0.5B Instruct Q4_K_M file](https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/blob/main/qwen2.5-0.5b-instruct-q4_k_m.gguf) into private app storage. It is approximately 491 MB. The app accepts only SHA-256 `74a4da8c9fdbcd15bd1f6d01d621410d31c6fc00986f5eb687824e7b93d7a9db`. A mismatch discards the partial file. No Python, Ollama, API key or model file copying is needed on the phone.
4. Tap Use offline. Confirm the On device label. In airplane mode, type a question about a short lesson. [llamadart 0.13.2](https://pub.dev/packages/llamadart/versions/0.13.2) runs the model on CPU to select one possible supporting passage from the first 40 lines or 2,400 characters, whichever comes first. Only an in-range nonempty line can be shown. If it picks the wrong passage, review the original text. Use self-checks for practice. Online Gemini handles conversational explanations and free-text assessment.
5. Open Offline study again to resume regular mode or delete the model and partial download. Switching modes clears the conversation. Offline mode is selected per session. Switching back requires fresh consent to send. Local AI performance and physical-phone operation are NOT TESTED YET.

## Implementation and privacy

- The installed APK contains a private proxy credential. Keep it within the intended household test. The Gemini API key belongs only in the server environment. Revoke and replace any API key pasted in chat before wider testing.
- The tutor reuses authenticated, rate-limited POST `/api/v1/lessons/generate` with mode `tutor`, an opaque session marker, source lines and a tutor object containing action, message, question, history, style and language. Supported actions are ask, hint and grade. Responses contain text, result and sourceLines. The server rejects structurally invalid citations and mismatched action results. This checks references and does not prove semantic support.
- Tutor context includes up to three recent exchanges. The app does not save the chat to the database. Closing, changing modes or advancing practice clears the conversation. The original online lesson generator still sends the selected preset. The tutor uses a style and omits the preset name. Google and the device speech service have their own data policies.
- The server launch and rebuild steps are in the README. Run Flutter tests and the release build sequentially. The generated Android plugin registrant differs between tests and release builds.

## Acceptance checks before student rollout

Use synthetic notes. On a physical device, check first run and update, camera and gallery, permission denial, TalkBack order, 200% text, landscape, a long note, installed voice languages, a call interruption, dictation corrections, failed network, model transfer pause and recovery, deletion and airplane-mode operation. Test malformed citations and compare answer meaning with sources. Do not treat a correct reference number as proof of grounding.

Student evaluation needs appropriate approval, accessible consent and voluntary participation. Ask each participant to choose supports, locate an explanation, ask a follow-up, check the source, practise, take a break and adjust the next round. Record task completion, help needed, confusing wording and qualitative feedback without identifiers. Allow skipping, stopping and withdrawal. Report observations separately from diagnoses. Educational benefit, model quality and sustained usability are NOT MEASURED YET. Physical Android and iOS coverage for this release is NOT TESTED YET.

