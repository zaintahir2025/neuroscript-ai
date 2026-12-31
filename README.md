# NeuroScript AI

NeuroScript AI is a privacy-first, AI-powered assistive learning application for students with diverse learning needs studying in inclusive educational settings, initially focusing on ADHD, autism and dyslexia. It supports school, college, university and other learning environments. Profiles are optional presentation preferences, not diagnoses. The app does not diagnose, assess or treat any condition.

Version: **0.7.0** (Android version code 7000). Single universal APK: `NeuroScript.apk` (65,968,925 bytes, SHA-256 `f256cef2057f28429df39157d81bd2652086dfd9365c6dcd119e2a5adfcbf55a`).

## Download and install

- **GitHub Release (recommended):** https://github.com/zaintahir2025/neuroscript-ai/releases/latest
- **Direct APK:** https://github.com/zaintahir2025/neuroscript-ai/releases/download/v0.6.0/NeuroScript.apk
- SHA-256: `1c7dd61ad6c3ce0963c0e3d51d7b5260504789c4b3be1c339941b684eb7786b7`
- Local build output: `apk/NeuroScript.apk` (not tracked in Git; binary is attached to the GitHub Release).

Copy the single APK to an Android phone and open it in the package installer. The user does not need Flutter, Dart, Android Studio, .NET, Python, Ollama, a laptop, ADB or a Wi-Fi link to a developer machine. The package needs Android 8.0 (API 26) or later. It is signed with the existing Android debug key for in-place update compatibility; it is not a store-signed production build.

On first Android start the app offers a one-time in-app download of the Qwen3 0.6B model (about 397 MB) from Hugging Face into private storage. It checks size and SHA-256 before use. After download, on-device AI runs without internet or a server. If memory/storage is low or the device is offline during first use, the rule-based coach still works offline.

## What the app does

- **Chat first.** The student talks to the assistant. Replies save in an encrypted local database.
- **Notes as text, PDF or photo.** PDF text is extracted on the device and photo text uses on-device Google ML Kit OCR. The learner reviews text before it is sent to a chat.
- **Study breakdowns.** Big picture, Key ideas, Step by step, Word help, Mind map, Check yourself, Flashcards and Exam focus, depending on the request.
- **Reply language.** English, Roman Urdu or Urdu.
- **Accessibility by choice.** General, ADHD, Dyslexia and Autism presentation presets; text size 100–200%; line spacing 1.3–2.0; letter spacing 0–2.0; reading ruler; focus mode; high contrast; reduced motion; read-aloud with passage highlighting; voice typing. Any preference can combine with any profile.
- **Honest source labels.** Replies show whether they came from Gemini, the proxy, the on-device model or the on-device coach.

## Answer sources and offline behavior

1. **Gemini online (private configured builds only):** direct with a build-time `GEMINI_API_KEY` or through the ASP.NET Core proxy with `PROXY_URL` and `API_KEY`. The public APK has no online credentials, so **Gemini is unavailable in the public build**. A deployed proxy is not verified in this repository.
2. **On-device Qwen3 0.6B (English):** downloaded inside the app on first local use; runs with `llamadart` on CPU (2 threads, 4096 context, 800 max tokens, 4-minute timeout). Needs enough free memory; otherwise the coach answers.
3. **On-device rule-based coach:** used for Roman Urdu/Urdu and when Qwen cannot run. It answers only from the learner's notes and works with no network, server, laptop or account.

The backend is optional and stateless. It validates requests, protects Gemini credentials in server environment variables, rate-limits calls and applies schema, citation and a conservative lexical source-support check to generated lessons.

## Screenshots (captured from the 0.6.0 release build on an emulator, offline)

| Onboarding | Offline chat reply | Settings |
|---|---|---|
| ![Onboarding](docs/images/01-onboarding.png) | ![Offline chat](docs/images/02-offline-chat.png) | ![Settings](docs/images/03-settings.png) |

The layout is shown on an emulator, not a physical phone. Ruler/focus-mode visual behavior and physical-device performance remain NOT TESTED YET.

## Build and test

```bash
flutter pub get
dart format .
flutter analyze
flutter test --coverage
dotnet restore server/NeuroScriptProxy/NeuroScriptProxy.sln
dotnet build server/NeuroScriptProxy/NeuroScriptProxy.sln --configuration Release
dotnet test server/NeuroScriptProxy/NeuroScriptProxy.sln --configuration Release
flutter build apk --release
```

Final 0.6.0 results: analyzer clean; 34 Flutter tests passed; backend 89 passed, 1 skipped (live Gemini), 0 failed; no vulnerable NuGet packages; universal release APK built and verified; emulator fresh install and offline chat checked. See `docs/TESTING_REPORT.md` and `docs/evidence/20261231-final-release.txt`.

## Privacy and security

Chat history and preferences stay in encrypted local SQLite (SQLite3MultipleCiphers in SQLCipher-compatible mode; key in `FlutterSecureStorage`). `allowBackup=false`. Photos/PDFs are read on the device. No accounts, ads, analytics or cloud sync. No secrets were found in the repository patterns or the final APK. See `docs/PRIVACY_AND_SECURITY.md` and `docs/SECURITY_AUDIT.md`.

## Known limitations

- **NOT TESTED YET:** physical-phone install, in-app 397 MB model download, real-device Qwen inference speed/quality, camera OCR accuracy, TTS/STT, hardware-backed keystore, keystore/data deletion, visual review of reading ruler/focus mode, and airplane-mode use on real hardware.
- **NOT TESTED:** live Gemini API, deployed ASP.NET Core proxy, multi-instance rate limits, iOS build (Windows host) and GitHub Actions run at the time of writing.
- **Signing:** the APK uses the existing debug certificate for in-place update compatibility, not a production release keystore. Store distribution needs a securely held release keystore (future signer changes will not update over this build).
- Accessibility conformance and learning outcomes are **NOT MEASURED YET**. Backend rate limits are in-memory and the proxy key is a shared client secret, not user authentication.

## Documentation and attribution

- [Documentation index](docs/README.md)
- [Architecture](docs/ARCHITECTURE.md), [API](docs/API.md), [Tech stack](docs/TECH_STACK.md), [Requirements](docs/requirements.md)
- [Accessibility](docs/ACCESSIBILITY_DESIGN.md), [AI fallback](docs/AI_FALLBACK_ARCHITECTURE.md), [Installation guide](docs/STUDY_ASSISTANT.md)
- [Third-party notices](THIRD_PARTY_NOTICES.md) and [repository integration report](REPOSITORY_INTEGRATION_REPORT.md)
- [Changelog](CHANGELOG.md)
