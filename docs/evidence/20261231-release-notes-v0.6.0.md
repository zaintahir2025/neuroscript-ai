# NeuroScript AI 0.6.0

Release date: 2026-12-31

Single universal Android APK for NeuroScript AI, a privacy-first AI-powered assistive learning app for students with diverse learning needs in inclusive education (initial focus: ADHD, autism and dyslexia). Supports school, college and university learners.

## Download

- **NeuroScript.apk** (universal: arm64-v8a, armeabi-v7a, x86_64)
- File size: **64,088,892 bytes**
- SHA-256: `1c7dd61ad6c3ce0963c0e3d51d7b5260504789c4b3be1c339941b684eb7786b7`
- Package: `ai.neuroscript.app`, version name `0.6.0`, version code `6000`
- Minimum Android: **Android 8.0 (API 26)**; target SDK 36

## Installation

1. Download `NeuroScript.apk` from this release.
2. Open it on the Android phone in the package installer and allow installation from this source if asked.
3. No laptop, Flutter, .NET, ADB, Ollama, account or developer Wi-Fi is needed.
4. On first start, read the short intro, pick a profile (General learner is the default) and use the app.
5. On first Android start, the app offers a one-time download of the Qwen3 0.6B on-device model (about 397 MB) into private storage. It checks exact size and SHA-256. After that, English on-device AI works offline. If the phone has low memory/storage or is offline at first use, the rule-based coach still answers offline. No WhatsApp file transfer is needed.

The APK is signed with the existing Android debug certificate (SHA-256 `2df89ba7a928e031a3326d9ef59ff06e0b8c75f836df6446f8a512e251800523`), matching earlier debug-signed builds so in-place update from the tracked 0.4.2 APK was tested. **This is not a production store signing key.** A future build signed with a different key cannot update over this package.

## Features

- Chat-first study assistant with encrypted local history.
- PDF text extraction and on-device Google ML Kit OCR for photos; learner reviews extracted text before chat.
- Study breakdowns: Big picture, Key ideas, Step by step, Word help, Mind map, Check yourself, Flashcards and Exam focus.
- English, Roman Urdu and Urdu replies.
- General, ADHD, Dyslexia and Autism presentation presets; combinable text size, line spacing, letter spacing, reading ruler, focus mode, high contrast, reduced motion, read-aloud and voice typing.
- Honest reply labels: Gemini, proxy, on-device model or on-device coach.
- Optional ASP.NET Core .NET 10 proxy with API key checks, rate limits, request validation, RFC 7807 errors and conservative lexical source-support checks. Backend prompt no longer sends disability category labels.

## AI and offline behavior

- **Public APK:** built with no Gemini key, no proxy key and no private server address. Online Gemini is **not available** in this APK. Offline English uses Qwen3 0.6B after the in-app download, then the rule-based coach. Roman Urdu/Urdu use the rule-based coach.
- **Online Gemini:** requires a private configured build and a deployed HTTPS proxy; no deployed proxy URL is verified in this repository. Gemini credentials belong only in server environment variables.
- App updates and docs: the app source repository is <https://github.com/zaintahir2025/neuroscript-ai>. The APK binary is attached to this release and is not tracked in Git.

## Accessibility improvements

- General learner profile avoids forcing a disability category.
- Reading ruler, focus mode, line spacing 1.3–2.0, letter spacing 0–2.0, text size up to 200%, high contrast and reduced motion are user-controlled and combinable with every profile.
- Predictable layouts, clear wording, read-aloud and large touch targets. Physical-device visual and screen-reader checks remain NOT TESTED YET.

## Bug fixes and cleanup in 0.6.0

- Removed unused MiniLM/ONNX native code, 23 MB model asset and ONNX Runtime dependency.
- Removed unused `mocktail` dev dependency, obsolete scripts and duplicate/outdated docs.
- Fixed backend chat test after removing disability category label from the provider prompt.
- Added conservative lexical source-support validation for generated lesson nodes/cards (not semantic grounding).
- Added tests for general profile, preference persistence/clamping and spacing rendering.

## Verification (2026-12-31)

- `flutter analyze`: no issues.
- `flutter test --coverage`: 34 passed, 0 failed.
- `dotnet build --configuration Release`: 0 warnings, 0 errors.
- `dotnet test --configuration Release`: 89 passed, 1 skipped (live Gemini), 0 failed; backend line coverage 87.67%, branch 71.08%.
- NuGet vulnerability scan: no vulnerable packages reported.
- APK `apksigner verify`: verifies (v2 scheme). No secret patterns found in extracted APK.
- Emulator (x86_64, network disabled): fresh install, onboarding, General profile selection, offline coach chat reply, Settings screen and in-place update from 0.4.2 to 0.6.0 verified. Screenshots are in the repository under `docs/images/`.
- Full evidence: `docs/evidence/20261231-final-release.txt`, `docs/TESTING_REPORT.md`, `docs/SECURITY_AUDIT.md`.

## Known limitations

- **NOT TESTED YET:** physical Android phone install/update, in-app 397 MB Qwen download, Qwen inference speed and reply quality, low-memory fallback, camera/photo OCR accuracy, TTS/STT, hardware-backed keystore, data deletion on device, reading ruler/focus mode visual review, and true airplane-mode use on real hardware.
- **NOT TESTED:** live Gemini API, deployed proxy, multi-instance rate limiting, iOS build (Windows host) and GitHub Actions results at release time.
- APK is debug-signed, not production-store signed.
- Accessibility conformance, OCR accuracy, Qwen quality and learning outcomes are NOT MEASURED YET.
- Proxy rate limits are in-memory; proxy API key is a shared client secret, not user authentication.
