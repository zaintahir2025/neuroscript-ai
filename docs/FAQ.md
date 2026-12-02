# Frequently Asked Questions (FAQ)

This document answers common architectural, privacy, clinical, and operational questions regarding NeuroScript AI.

---

## 1. Architecture & Design Decisions

### Why does the app process notes on-device?

The M1–M3 app performs image preprocessing and OCR on-device, stores study data in its encrypted database, and runs review scheduling locally. Camera images and gallery images are not sent to the proxy.

### What does the ASP.NET Core proxy do in the current app?

The M3 proxy authenticates and rate-limits requests. Its mock endpoint is exercised separately by API tests and does not call Gemini or another AI provider. The M1–M3 mobile capture flow does not submit notes to it.

### Why did you migrate from sqlcipher_flutter_libs to sqlite3mc?

`sqlcipher_flutter_libs` is end-of-life and lacks ongoing upstream maintenance. `sqlite3mc` (SQLite3MultipleCiphers 3.9.1) is actively maintained, supports Dart Native Assets and build hooks, and provides complete SQLCipher-compatible 256-bit AES encryption (`PRAGMA cipher = 'sqlcipher'`). See [`docs/adr/ADR-004-sqlite3mc-encryption-migration.md`](adr/ADR-004-sqlite3mc-encryption-migration.md).

---

## 2. Privacy & Data Security

### What is stored on my mobile device?

All raw note transcripts, SHA-256 document hashes, lesson titles, concept map graphs, flashcards, and spaced repetition review metrics are stored in a local SQLite database encrypted with 256-bit AES via `sqlite3mc`. The database encryption key is kept in hardware-backed keystores (`FlutterSecureStorage`).

### What leaves my phone and goes to the server?

The M1–M3 mobile capture flow keeps confirmed transcript text on the device. Raw camera photos, gallery images, and Leitner review intervals also remain on your device.

### Does Google train foundational models on my lecture notes?

The current M1–M3 runtime does not send note lines to Google. The M3 proxy returns mock lesson data. Any future external AI integration will need a separate privacy review before it is enabled.

---

## 3. Cognitive Accommodation & Accessibility

### Is NeuroScript AI a clinical diagnostic tool?

**No.** NeuroScript AI does not diagnose ADHD, Dyslexia, or Autism Spectrum conditions. The three profiles are visual, sensory, and pacing accommodations built upon published accessibility literature (e.g. W3C WCAG 2.1 AA and British Dyslexia Association guidelines). Learners are free to select whichever profile feels most comfortable.

### Why are ADHD study sessions capped at 5 cards?

Learners with ADHD frequently experience executive dysfunction and dopamine fatigue when facing large, open-ended study decks. By hard-capping sessions at 5 cards, the learner achieves immediate task completion, receives positive visual reinforcement, and avoids task paralysis.

### How does the Dyslexia profile help with reading?

The Dyslexia profile replaces stark white backgrounds (`#FFFFFF`) with a warm, anti-glare cream tone (`#FBF8EE`), which mitigates scotopic visual sensitivity (Meares-Irlen syndrome). Furthermore, it increases letter tracking (+0.6) and relaxes line height (1.6) using dark charcoal text (`#2B2D42`) to prevent visual crowding.

---

## 4. Operational Guarantees & Limitations

### Can I use the app completely offline?

**Yes for existing sets; partially for new sets:**

* **Offline Capabilities:** You can open your library, study existing flashcards, flip cards, advance through Leitner boxes, explore concept maps, and adjust settings with zero internet connectivity.
* **M3 Demo Requirement:** Requesting a demo study set from reviewed note lines requires reaching the backend proxy. The current runtime does not generate lessons offline.

### What happens if I uninstall the app?

Because the 256-bit encryption key is stored in the operating system's secure keystore (KeyStore / Keychain), uninstalling the application purges the key. If you reinstall the app, a new encrypted database will be created. Previously unbacked-up encrypted databases cannot be recovered.

### How accurate is the OCR on messy handwriting?

Google ML Kit provides deep convolutional feature extraction on Latin script. However, optical accuracy varies with penmanship clarity, ink contrast, and camera lighting. NeuroScript AI provides an **Interactive Line Review Screen** specifically so you can review, edit typos, merge lines, and confirm text before flashcards are generated.
