# Physical Device Verification & Platform Setup Matrix

**Project:** NeuroScript AI  
**Milestone:** 3  
**Project platform target:** Android (API 24+) and iOS (iOS 14+ as stated in `AGENTS.md`).
**Verification status:** `docs/evidence/` contains dated logs for local host tests, release builds, and Android emulator runs (including gallery-image checks on emulator NeuroScript4009). None of these logs records a physical-phone camera run or an iOS run. Physical-device camera, OCR, secure-storage and iOS behavior remain NOT TESTED YET. Configuration and automated tests are not substitutes for physical-device verification.

---

## 1. Physical Device Verification Matrix

| Capability / Subsystem | Physical Android (Phone / Tablet) | iOS Setup & Verification | Verification Status | Notes |
|---|---|---|---|---|
| **Camera Capture** | Permission declared (`android.permission.CAMERA`) | Usage description declared (`NSCameraUsageDescription`) | **NOT TESTED YET** | Configuration is not evidence of physical operation. |
| **Photo Gallery Ingestion** | Permission/picker configuration present | Usage description declared (`NSPhotoLibraryUsageDescription`) | **NOT TESTED YET** | Widget tests use controlled selections; physical picker behavior is unverified. |
| **On-Device OCR (ML Kit)** | Configured via Google ML Kit Android dependencies | Configured via `Podfile` GoogleMLKit pod bindings | **NOT TESTED YET** | Google ML Kit Latin recognizer integrated. Physical device inference latency NOT MEASURED YET. |
| **Encrypted Database** | Configured (sqlite3mc SQLCipher-compatible mode) | Configured (sqlite3mc SQLCipher-compatible mode) | **NOT TESTED YET** | AES-256 encryption verified in automated unit tests (`encryption_verification_test.dart`). Physical disk extraction on rooted hardware NOT TESTED YET. |
| **Per-Device Rate Limiting** | Configured (install ID via `FlutterSecureStorage`) | Configured (install ID via secure storage plugin) | **NOT TESTED YET** | Proxy client and server have automated tests. Physical-device persistence and app-to-proxy round-trip NOT TESTED YET. |
| **Network Gateway Security** | Configured (`android.permission.INTERNET`) | Configured (`NSAppTransportSecurity`) | **NOT TESTED YET** | Proxy has API tests. Demo builds can call it after consent. Physical cellular/WiFi round-trip NOT TESTED YET. |
| **Accessibility & Scaling** | Theme and app text-scaling controls are implemented | Theme and app text-scaling controls are implemented | **NOT TESTED YET** | Selected contrast and layout tests exist. Physical screen-reader and intended-user audits are NOT TESTED YET. |

---

## 2. Platform Configuration Details

### 2.1 iOS Configuration

The Podfile and Xcode project use iOS 15.5. The proposed iOS 14 target is unsupported by this configuration. iOS builds are NOT TESTED YET.
- Privacy disclosures configured in `ios/Runner/Info.plist`:
  - `NSCameraUsageDescription`: *"NeuroScript uses the camera to scan your study notes on your device."*
  - `NSPhotoLibraryUsageDescription`: *"NeuroScript needs photo library access to allow selecting handwritten study notes from your gallery."*

### 2.2 Android Configuration

- Permissions declared in `android/app/src/main/AndroidManifest.xml`
  - `android.permission.INTERNET`: Required for ASP.NET Core cloud proxy communication.
  - `android.permission.CAMERA`: Required for camera viewfinder and photo capture.
- ProGuard rules configured in `android/app/proguard-rules.pro` to prevent R8 minification stripping of ML Kit classes in release APKs.
