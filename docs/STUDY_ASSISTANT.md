# Installation and User Guide

Date: 2026-12-31. This guide describes the single Android package `NeuroScript.apk` (version 0.8.0, version code 8000).

## Install on Android

1. Get the APK from the GitHub Release page for version 0.8.0 or copy `apk/NeuroScript.apk` to the phone.
2. Open the APK file in the Android package installer (or share it as a single document, subject to the app's file-size limit). Allow installation from that source if Android asks.
3. The app needs no laptop, Flutter, Ollama, Wi-Fi network or developer account for offline use. Cloud AI and sync use the approved Supabase backend when the learner signs in and allows cloud AI.
4. The package requires Android 8.0 (API 26) or later and an ARM64 phone for on-device model use. Other ABIs can use the rule-based coach where native libraries are not present.

The package is signed with the Android debug key. It can update an earlier installation signed with the same debug key. It is not production-store signed. See `README.md` and release notes for limits.

## First start

- Read the short privacy/consent screen and choose a study profile. "General learner" is the default and needs no disability category.
- All profiles can use any accessibility setting: text size, line spacing, letter spacing, reading ruler, focus mode, high contrast, reduced motion, reply language and read-aloud.
- The app opens on Home with four main tabs: Home, AI Chat, Study Library and Profile. The on-device Qwen3 0.6B model (about 397 MB) is downloaded on request from AI Setup or Settings; the app checks exact size and SHA-256 before use. The model is NOT included in the APK. If the phone has too little memory or storage, or is offline, the app uses the rule-based coach instead.

## Using the app

- Type a question, paste notes, or attach a PDF or photo. PDF and photo text are read on the device; the learner reviews the text before it is sent to a chat.
- Send a message. The reply label tells you the actual source: Supabase Edge Function, Gemini (personal key), on-device model, on-device coach or safety notice.
- Replies with study sections show buttons to open flashcards, a quiz or a mind map, or save them to the Study Library.
- Sign in from Profile to sync profile details, notes, study sets and chats. Account deletion is available from Profile.
- Open Settings to change profile, reading controls, language, cloud AI consent, and to read the About/Privacy text.
- When signed in with cloud consent on, the app uses the approved Supabase Edge Function `ai-chat`. Guests use on-device Qwen for English, then the rule-based coach; Roman Urdu and Urdu always use the rule-based coach. A personal Gemini key is optional for developer testing.

## What is verified

- Automated checks for 0.8.0: Flutter analyze clean; 54 Flutter tests passed; Deno type check passed in CI (not run locally); universal release APK built and inspected (see `docs/evidence/20261231-final-review-0.8.0.txt`).
- NOT TESTED YET on a physical phone: APK install/launch, live sign in/sync/account deletion, in-app 397 MB download, model inference speed/quality, encrypted keystore backing, camera OCR accuracy, accessibility/screen-reader audit, and independent airplane-mode use on real hardware.
- Hosted Supabase migrations, deployed Edge Function and live Gemini through it: NOT TESTED YET.
