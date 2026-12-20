# ADR-004: sqlite3mc for Encrypted Local SQLite

## Status

Accepted

## Date

2026-10-31

## Context

The app stores confirmed student transcripts and study state locally. The database connection must select the project's configured cipher and stop if that setup cannot be verified, rather than silently continuing with the intended encrypted configuration inactive.

## Decision

Use `sqlite3` with SQLite3MultipleCiphers (`sqlite3mc`) in SQLCipher-compatible mode. The native connection selects the cipher, applies the key, and checks that the cipher library is available. The database key is generated in the app and stored using `FlutterSecureStorage`. See `lib/data/database/connection/connection_native.dart` and [DATA_MODEL.md](../DATA_MODEL.md).

If the cipher setup or its runtime check fails, the connection throws `DatabaseEncryptionException`. Automated tests cover selected encrypted-file and wrong-key behavior. They do not establish platform keystore/keychain behavior or resistance to physical-device extraction; those are NOT TESTED YET.

## Consequences

The app depends on the native sqlite3mc build integration. If the key is lost, the encrypted database cannot be opened. Backup, key recovery, and physical-device security behavior require separate verification.

## Alternatives considered

The project previously used a different SQLite encryption package. It was replaced by the current sqlite3mc integration. Application-level field encryption was not selected because the project requires encrypted SQLite storage and relational queries; no claim is made about the general suitability of other approaches.
