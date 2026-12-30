# Privacy and Security

Date: 2026-12-31.

NeuroScript AI is used by learners who may be children. The public 0.6.0 APK collects no account data and has no ads, analytics or tracking.

## What stays on the device

- Chat sessions, messages, attached extracted text and preferences are stored in an encrypted local SQLite database (Drift + sqlite3mc in SQLCipher-compatible mode).
- The 256-bit database key and the random install ID are kept in `FlutterSecureStorage`. The database code checks that sqlite3mc is active and throws if encryption setup fails.
- Photos and PDFs are read on the device. Only extracted text the learner sends is kept in chat history.
- On-device Qwen model files live in private app storage. No note text is sent anywhere during local inference or when the rule-based coach answers.

## When data leaves the device

- **Public APK:** no Gemini key, proxy URL credential or backend address is configured. It uses on-device Qwen (English) and the rule-based coach only. Nothing is sent to a server.
- **Online-configured private build:** after the user sends a message, message history and attached text go to the configured AI service (Gemini directly or through the proxy). The proxy keeps Gemini credentials only in server environment variables. The learner's profile category label is not sent to the backend prompt style step; only a style instruction is used. Such configured builds are private and must not be released publicly with embedded keys.
- The model download fetches the Qwen3 0.6B GGUF from the pinned Hugging Face URL over HTTPS. It checks exact byte size and SHA-256 before moving the file into place. No personal data is sent in that request.

## Permissions and backup

Android manifest declares INTERNET, ACCESS_NETWORK_STATE, CAMERA and RECORD_AUDIO (audio only when the user starts dictation; camera only when attaching a photo). `android:allowBackup="false"` prevents Android cloud backup of app data. Storage writes are to private app storage; legacy external storage permission is removed. Runtime permission and denial behavior on a physical device is NOT TESTED YET.

## Data deletion

Settings and About provide privacy text. `AppDatabase.clearAllData()` deletes rows, closes and removes the database file, and deletes the stored database key. Clearing app data or uninstalling also removes private files and the key; old encrypted data cannot be recovered without the key. Device-level deletion testing is NOT TESTED YET.

## Backend security

- `NEUROSCRIPT_PROXY_API_KEY` is required for `/api/v1/*`; comparison is constant-time.
- Per-install and per-network in-memory rate limits, body size limit (256 KB), line/character limits, request timeout, RFC 7807 errors, correlation IDs and security headers are implemented.
- Gemini credentials stay server-side. Logs contain metadata only (masked install ID, profile label, counts, status, elapsed time), not note text.
- Rate limits do not coordinate across multiple instances. Proxy key is a shared client secret, not user authentication. No proxy deployment URL is verified in this repository.

## Public build hygiene

- The release APK is built with no `GEMINI_API_KEY`, `API_KEY` or private `PROXY_URL` define.
- No secrets, keystores, `.env` files or private server addresses are tracked. The final audit checked current files, Git history patterns and strings in the APK; see `SECURITY_AUDIT.md` and `docs/evidence/`.
- No TLS bypass or cleartext exception is configured.

## Not verified

Physical-device keystore/hardware backing, screen lock behavior, proxy deployment TLS/secrets, multi-instance limits, Google data retention and privilege extraction tests are NOT TESTED YET. No method can guarantee every future vulnerability is absent.
