# Installation and User Guide

Date: 2026-12-31. This guide describes the single Android package `NeuroScript.apk` (version 0.6.0, version code 6000).

## Install on Android

1. Get the APK from the GitHub Release page for version 0.6.0 or copy `apk/NeuroScript.apk` to the phone.
2. Open the APK file in the Android package installer (or share it as a single document, subject to the app's file-size limit). Allow installation from that source if Android asks.
3. The app needs no laptop, Flutter, .NET, Ollama, Wi-Fi network or developer account.
4. The package requires Android 8.0 (API 26) or later and an ARM64 phone for on-device model use. Other ABIs can use the rule-based coach where native libraries are not present.

The package is signed with the Android debug key. It can update an earlier installation signed with the same debug key. It is not production-store signed. See `README.md` and release notes for limits.

## First start

- Read the short privacy/consent screen and choose a study profile. "General learner" is the default and needs no disability category.
- All profiles can use any accessibility setting: text size, line spacing, letter spacing, reading ruler, focus mode, high contrast, reduced motion, reply language and read-aloud.
- On first Android start, the app begins a one-time download of the on-device Qwen3 0.6B model (about 397 MB) from Hugging Face to private storage. It checks exact size and SHA-256 before use. If the phone has too little memory or storage, or is offline, the app uses the rule-based coach instead.
- The first download is the only step that needs internet for offline AI. After it completes, Qwen inference works without internet or a server. The model is NOT included in the APK and NOT transferred through WhatsApp.

## Using the app

- Type a question, paste notes, or attach a PDF or photo. PDF and photo text are read on the device; the learner reviews the text before it is sent to a chat.
- Send a message. The reply label tells you the actual source: Gemini, server, on-device model, or on-device coach.
- Open Settings to change profile, reading controls, language, and to read the About/Privacy text.
- When no online AI is configured (the public APK), Gemini and proxy calls are not available. The app uses on-device Qwen for English, then the rule-based coach; Roman Urdu and Urdu always use the rule-based coach.

## What is verified

- Automated checks: Flutter analyze clean; 34 Flutter tests; 89 backend tests passed and 1 live Gemini test skipped; backend line coverage 87.67%; universal release APK built and inspected; fresh install/update checked on the available emulator (see `docs/evidence/`).
- NOT TESTED YET on a physical phone: in-app 397 MB download, model inference speed/quality, encrypted keystore backing, camera OCR accuracy, accessibility/screen-reader audit, and independent airplane-mode use on real hardware.
- Live Gemini and a deployed proxy: NOT TESTED.
