# Evaluation and Evidence Boundaries

Date: 2026-12-31. Version 0.6.0.

## Verified in the final run

- `flutter analyze`: no issues.
- `flutter test --coverage`: 34 tests passed. Dart line coverage from `coverage/lcov.info`: 896 / 4,194 lines (about 21.4%); this is overall coverage, not per-feature accuracy.
- `dotnet build ... --configuration Release`: 0 warnings, 0 errors.
- `dotnet test ... --configuration Release`: 90 total, 89 passed, 1 skipped (live Gemini), 0 failed. Backend line coverage 87.67%, branch coverage 71.08%.
- `dotnet list ... package --vulnerable --include-transitive`: no vulnerable packages reported.
- Universal release APK built, package metadata/signature/ABIs/secret scan checked; emulator install and launch checked (see `docs/evidence/20261231-final-release.txt`).

## NOT TESTED YET / NOT MEASURED YET

- Physical-phone install, in-app Qwen 397 MB download, inference speed and reply quality, low-memory gate, airplane-mode offline chat.
- Hardware-backed keystore and encrypted database extraction resistance.
- Camera/gallery permission denial and real handwriting OCR accuracy (CER/WER).
- Screen-reader behavior, full WCAG audit, student usability and learning outcomes.
- iOS build/run.
- Live Gemini, deployed ASP.NET Core proxy, TLS/HSTS, multi-instance rate limits.

Do not cite earlier milestone numbers (OCR benchmarks, grounding scores, emulator Qwen timings) as results for 0.6.0 unless the matching evidence file is read and dated. Earlier evidence logs are historical.
