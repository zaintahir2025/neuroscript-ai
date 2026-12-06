# Frequently Asked Questions (FAQ)

This document answers common architectural, privacy, clinical, and operational questions regarding NeuroScript AI.

---

## 1. Architecture & Design Decisions

### Why does the app process notes on-device?

The app performs image preprocessing and OCR on-device, stores study data in its encrypted database, and runs review scheduling locally. Camera/gallery images and confirmed transcript text are not sent to a remote service by the current app flow.

### What does the ASP.NET Core proxy do in the current app?

The M3 proxy scaffold authenticates and rate-limits lesson requests and returns deterministic mock lessons. It is exercised separately; the mobile capture/review flow does not call it.

### Why did you migrate from sqlcipher_flutter_libs to sqlite3mc?

`sqlcipher_flutter_libs` is end-of-life and lacks ongoing upstream maintenance. `sqlite3mc` (SQLite3MultipleCiphers 3.9.1) is actively maintained, supports Dart Native Assets and build hooks, and provides complete SQLCipher-compatible 256-bit AES encryption (`PRAGMA cipher = 'sqlcipher'`). See [`docs/adr/ADR-004-sqlite3mc-encryption-migration.md`](adr/ADR-004-sqlite3mc-encryption-migration.md).

---

## 2. Privacy & Data Security

### What is stored on my mobile device?

Confirmed note transcripts, SHA-256 document hashes, study-unit data, flashcards, and review metrics are stored in a local SQLite database encrypted with sqlite3mc in SQLCipher-compatible mode. The database key is managed through `FlutterSecureStorage`; physical hardware backing is NOT TESTED YET.

### What leaves my phone and goes to the server?

Confirmed transcript text, raw camera/gallery photos, and Leitner review intervals stay on the device. The current app does not send them to a server.

### Does Google train foundational models on my lecture notes?

The current app does not send lecture notes to Google. The M3 proxy uses a deterministic mock provider and does not call Gemini. Any future AI feature would need its own privacy review before use.

---

## 3. Cognitive Accommodation & Accessibility

### Is NeuroScript AI a clinical diagnostic tool?

**No.** NeuroScript AI does not diagnose ADHD, Dyslexia, or Autism Spectrum conditions. The three profiles are visual, sensory, and pacing accommodations built upon published accessibility literature (e.g. W3C WCAG 2.1 AA and British Dyslexia Association guidelines). Learners are free to select whichever profile feels most comfortable.

### Why does the ADHD profile use a five-card queue cap?

The app's queue builder uses five cards for the ADHD profile and ten by default for the other profiles. This is an app design choice; its effect on study outcomes is NOT MEASURED YET. The profiles are optional presentation/pacing choices, not diagnoses.

### How does the Dyslexia profile help with reading?

The Dyslexia profile uses a warm cream background (`#FBF8EE`), dark charcoal text (`#2B2D42`), and profile-specific text spacing. These are adjustable presentation choices; the app does not claim a medical effect.

---

## 4. Operational Guarantees & Limitations

### Can I use the app completely offline?

**Yes for the bundled study units and saved local data.** The app can also scan and store a confirmed transcript offline.

* **Offline Capabilities:** You can open your library, study existing flashcards, flip cards, advance through Leitner boxes, explore concept maps, and adjust settings with zero internet connectivity.
* **Scanned-note study units:** Creating flashcards or concept maps from a new scan is planned for a later milestone. M1–M3 confirms and saves the transcript only.

### What happens if I uninstall the app?

The app stores its database key through FlutterSecureStorage and the platform secure-storage facilities. Exact uninstall and recovery behavior can depend on platform settings and is NOT TESTED YET on physical devices. If the key is removed, an existing encrypted database cannot be opened.

### How accurate is the OCR on messy handwriting?

Google ML Kit recognizes Latin text on-device, but OCR accuracy varies with handwriting, focus, and lighting. Real handwriting CER/WER measurements are NOT MEASURED YET. The line review screen lets you correct the transcript before saving it. The current app does not generate flashcards from that scan.
