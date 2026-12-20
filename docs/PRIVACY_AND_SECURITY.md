# Privacy and Security

This page describes the M1–M3 mobile app and its separately runnable ASP.NET Core proxy scaffold.

The [study assistant guide](STUDY_ASSISTANT.md) describes chat consent, device speech services, optional offline downloads and what leaves the phone. The private Wi-Fi build contains the proxy credential and should never be published.

## Mobile app data flow

Capture, preprocessing, and OCR run on the device. The app computes a normalized SHA-256 hash and stores the reviewed transcript locally. Confirmation alone keeps data local. Existing study units are bundled JSON seeds.

The separately runnable M3 proxy endpoint accepts note data from API callers, validates it, and returns a mock or Gemini lesson. The optional online action sends reviewed text, hash, profile, mode, version and installation ID after consent. Proxy request content is processed in memory and is not persisted by the service.

## On-device database encryption

On Android and iOS, `lib/data/database/connection/connection_native.dart`:

1. Reads a database key from `FlutterSecureStorage`, or creates 32 random bytes and stores their Base64 representation.
2. Opens the SQLite database with sqlite3mc in SQLCipher-compatible mode.
3. Applies the key and checks that `sqlite3mc_version()` returns a value.
4. Throws `DatabaseEncryptionException` if configuration or verification fails.

This prevents the app from silently continuing when the configured encryption library is unavailable. It does not establish that every user device has hardware-backed storage; key protection is provided by the platform/plugin implementation. `test/encryption_verification_test.dart` contains automated key and encrypted-file checks. Real-device extraction testing is NOT TESTED YET.

`AppDatabase.clearAllData()` removes local rows, closes and removes the app database file, then deletes the stored database key. Losing that key makes the encrypted database unreadable. Backups and key recovery are not implemented in this scope. When a nonempty study database has no available key, startup stops without generating a replacement. Retry after unlocking the device. Reset requires confirmation and permanently discards local study data. It cannot recover old notes.

## Proxy security boundary

The standalone proxy code:

- Expects `NEUROSCRIPT_PROXY_API_KEY` in server configuration/environment for lesson requests and uses a fixed-time comparison for the supplied key.
- Applies a per-install in-memory rolling-window rate limit (default 20 requests per 60 seconds).
- Limits request body size, line count, and total line characters.
- Returns structured error responses and logs operational metadata such as masked install ID, profile, counts, status, and elapsed time.
- Does not contain a database or persistent request-log store. Rate-limit timestamps are held in process memory.
- Defaults to mock. In Gemini mode Google receives the reviewed text and style instructions derived from the preset. Review provider data terms before using real notes. Google retention is NOT TESTED YET.

For local API development, set `NEUROSCRIPT_PROXY_API_KEY` in the server process environment. The PowerShell Gemini launcher reads server/.env for local use. A deployed service must use independently provisioned secrets and reviewed network settings.

## Data inventory

| Data | Current mobile app | Separate proxy endpoint |
| --- | --- | --- |
| Camera/gallery image bytes | Processed locally; not submitted by capture/review UI | Not expected by the endpoint |
| Confirmed OCR transcript | Saved in local encrypted database | Request body field for callers that use the proxy endpoint after consent |
| SHA-256 document hash | Saved locally for duplicate detection | Request body field for callers that use the proxy endpoint |
| Lesson, flashcards, review state | Local database; an online request can create a lesson | Mock or Gemini response; not persisted by proxy code |
| Learner profile | Stored locally | Request field for callers that use the proxy endpoint |
| Install ID | Stored through `FlutterSecureStorage` when proxy client needs it; memory fallback exists | Used for per-install rate limiting and masked operational logs |
| Review history | Local database | Not included in the current proxy request |

## Limits and items not verified

- Physical-device encryption, keystore/keychain behavior, and proxy network round-trips are NOT TESTED YET.
- Security testing of a deployed proxy, TLS configuration, backups, key rotation, and multi-instance rate limiting is NOT TESTED YET.
- OCR text is sensitive learner data. The shared APK keeps text on device. Only send non-sensitive example notes to a trusted demo service.
