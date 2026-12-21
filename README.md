# NeuroScript AI

NeuroScript AI is a mobile learning assistant for university students with dyslexia, ADHD, or autism. Its purpose is to help students work with study material through adjustable presentation, review, and note-transcription tools. The initial project scope focuses on these three groups; support for additional disabilities is future scope. The profiles are interface presets, not diagnoses or clinical recommendations. Students differ, including within each group, so the app does not claim that one preset suits everyone.

Open **Study assistant** from a lesson to ask follow-up questions, see cited note lines, listen to text, dictate a draft or practise at your own pace. For setup and evaluation steps, see the [study assistant guide](docs/STUDY_ASSISTANT.md).

## Android phone test

The public Android release package is `apk/NeuroScript.apk` (0.4.2, build 4012). It has no proxy credential and uses bundled or local study sets, OCR, review and on-device assistant practice. It is also attached to [GitHub Releases](https://github.com/zaintahir2025/neuroscript-ai/releases).

The private Android test build is `apk/NeuroScript-Gemini-WiFi.apk` (4012). This locally generated file is excluded from version control. It uses the debug signing key and is intended for private Wi-Fi testing only. Both packages use the debug signing key and are not production store builds.

Use an in-place update to preserve saved notes. Local study cards use rules. Optional Android offline passage selection has a separate model download.

### Private Wi-Fi test

Keep the Gemini APK private because it contains the proxy client credential. The Gemini API key stays on the server. Use a confirmed free-tier project for zero-cost testing.

1. In PowerShell 7, publish the .NET service with `dotnet publish server/NeuroScriptProxy/NeuroScriptProxy.csproj -c Release -o build/phone-proxy`. Configure `server/.env` as described below.
2. Run `./tool/phone-https.ps1` on the laptop and keep it awake. The default Wi-Fi address is 192.168.1.21. Run `./tool/phone-https.ps1 -BuildApk` to build the matching private APK. If the address changes, use the same new `-Address` for both commands and rebuild the APK.
3. Connect the phone to the same trusted Wi-Fi. Open Settings → Security & Privacy → Online lessons and tap the sync icon. This checks server reachability without calling Google. For generation, use a fresh synthetic scan and select **Save & Create Flashcards & Mind Map**. Existing lessons reopen without regeneration.

## Gemini lessons in development builds

Use PowerShell 7 from the repository root. For a new checkout, copy `server/.env.example` to `server/.env` and fill in two different credentials. Keep the ignored file private. Never pass the whole file to Flutter.

1. Run `dotnet build server/NeuroScriptProxy/NeuroScriptProxy.sln` and `./server/run-gemini.ps1 -TestLive` to send a synthetic example to Google. The live check may incur API charges.
2. Run `./server/run-gemini.ps1` to serve the proxy at `https://localhost:7076` with a trusted development certificate. For a phone, provide a trusted HTTPS endpoint reachable from the phone. Phone localhost points to the phone itself.
3. In another terminal run `./tool/run-online.ps1 -ProxyUrl https://your-trusted-proxy-host`. Only the proxy client credential goes into Flutter. It can be extracted from a build. Keep these builds private.
4. Review a new scan or open a saved scan without an existing lesson. Read the disclosure before sending. Check generated cards and concept links against the notes. Regular builds without proxy configuration retain local generation.

For deployment, inject `LESSON_PROVIDER=gemini`, `GEMINI_MODEL`, `GEMINI_API_KEY` and `NEUROSCRIPT_PROXY_API_KEY` in the server environment. Without a provider setting the server uses the mock. Public deployment and physical-device operation are NOT TESTED YET.

## Current capabilities and pending milestones

| Area | Current implementation | Evidence boundary |
| --- | --- | --- |
| Study material | Three bundled JSON study units, with flashcards and concept maps | Seed data is included under `assets/seed/`. |
| Profiles and display | ADHD, dyslexia, and autism presentation presets; text scaling, high contrast, and reduced-motion settings | These preferences have not been evaluated with students. |
| Review | Five-box Leitner scheduling; queue limit is five cards for the ADHD preset and ten for other presets by default | This describes code behavior; it does not establish learning benefit. |
| Note capture | Camera or gallery image selection, preprocessing in a Dart isolate, Google ML Kit Latin text recognition, and an editable transcript | Handwriting accuracy and physical-device behavior are NOT MEASURED YET / NOT TESTED YET. |
| Local storage | Drift database using sqlite3mc in SQLCipher-compatible mode; database key uses `FlutterSecureStorage` | Automated checks exist; physical-device key storage behavior is NOT TESTED YET. |
| Proxy | Separate ASP.NET Core service with Gemini and mock lesson providers | Optional after consent in configured builds. The shared APK works offline. |
| M4 — Generation and validation | Gemini lessons and tutoring through the local proxy. Citation range and schema checks. Optional on-device passage selection. | Semantic grounding and local-model accuracy are NOT MEASURED YET. |
| M5 — Accessible study | Short self-paced rounds, adjustable explanations, speech controls and optional support check-ins. | Physical speech and screen reader testing is NOT TESTED YET. Student benefit is NOT MEASURED YET. |
| M6 — Evaluation and handover | Setup guide and test protocol available. | Participant review and full hardware testing are NOT TESTED YET. |

Pending scope follows the [milestone roadmap](docs/ROADMAP.md). Candidate technologies for later milestones are tracked in [TECH_STACK.md](docs/TECH_STACK.md).

## Data flow

```mermaid
flowchart LR
    A[Bundled study units] --> B[Encrypted local database]
    B --> C[Flashcards and concept maps]
    C --> D[Leitner review]
    E[Camera or gallery] --> F[Image preprocessing in Dart isolate]
    F --> G[On-device Google ML Kit OCR]
    G --> H[Editable transcript]
    H --> I[Confirm and hash transcript]
    I --> B
```

## Run the mobile app

### Prerequisites

- Flutter SDK `>=3.47.5` and Dart SDK `^3.13.4`
- Android SDK for Android API 24 or later, or macOS with Xcode for iOS
The Podfile and Xcode project use iOS 15.5. The proposed iOS 14 target is unsupported by this configuration. iOS builds are NOT TESTED YET.

```sh
flutter pub get
flutter run
```

Regenerate Drift code after changing database declarations:

```sh
dart run build_runner build --delete-conflicting-outputs
```

## Run the separate proxy

The proxy can be started independently for API development. Its generation endpoint requires a server-side `NEUROSCRIPT_PROXY_API_KEY` and defaults to a mock provider. The optional online action is available after saving a scan.

```sh
dotnet run --project server/NeuroScriptProxy --launch-profile http
```

The health route is `GET /health`. See [API.md](docs/API.md) for the current endpoint contract and limitations.

## Checks

```sh
dart format .
flutter analyze
flutter test
dotnet build server/NeuroScriptProxy/NeuroScriptProxy.sln
dotnet test server/NeuroScriptProxy/NeuroScriptProxy.sln
flutter build apk --debug
```

These are the project check commands; this README does not report a result for any run. See [TESTING.md](docs/TESTING.md) for what the tests cover and what remains untested.

## Milestones

See the [study assistant guide](docs/STUDY_ASSISTANT.md) for the private build and known limits.

## Important limits

- The app does not diagnose, treat, or assess dyslexia, ADHD, or autism.
- The profile presets and study tools have not been evaluated for their effects on learning, reading comfort, attention, or sensory experience: NOT MEASURED YET.
- Real-device camera, OCR, and secure-storage behavior: NOT TESTED YET.
- Handwriting recognition accuracy and capture-to-study-unit performance: NOT MEASURED YET. Confirmed scans are saved as transcripts. A saved scan can create a study set with local rules, or with Gemini after consent in configured builds.
- The proxy is a separate service with selectable providers; deployed service security is NOT TESTED YET.

## Documentation

- [Documentation index](docs/README.md)
- [Accessibility and learner profiles](docs/ACCESSIBILITY_DESIGN.md)
- [System requirements](docs/requirements.md)
- [Personas](docs/personas.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Data model](docs/DATA_MODEL.md)
- [Privacy and security](docs/PRIVACY_AND_SECURITY.md)
- [API specification](docs/API.md)
- [Roadmap](docs/ROADMAP.md)
- [Evaluation traceability](docs/EVALUATION.md)
- [Device verification](docs/DEVICE_VERIFICATION_MATRIX.md)
- [Technical stack](docs/TECH_STACK.md)
- [Development setup](docs/DEVELOPMENT.md)
- [Testing guide](docs/TESTING.md)
- [Contributing](CONTRIBUTING.md)
