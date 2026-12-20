# OCR Text Fixture Notes

`dataset.json` contains two records with subject and reference text lines. It has no scanned page images and is not an empirical OCR benchmark dataset. The current Flutter tests verify CER/WER calculation helpers separately; they do not compare ML Kit output against these records or measure handwriting accuracy.

- `note_001`: Photosynthesis reference text.
- `note_002`: Computer science/algorithm reference text.

The `lighting`, `paper`, and `authorId` fields are descriptive fixture metadata. They do not establish that a physical sample was captured under those conditions. Real handwriting image samples and CER/WER results are **NOT MEASURED YET**.

## Compare raw and processed OCR

Run `dart tool/ocr_report.dart docs/testdata/ocr/dataset.json observations.json` from the project root. Supply a JSON object keyed by each sample ID. Each value must contain `raw` and `processed` strings from the same image, with lines separated by newline characters. Use an empty string for a genuine empty recognition result. Missing observations stop the report.

The tab-separated output lists rates as fractions per sample, lighting condition and variant. CER compares Unicode code points including whitespace. WER splits on whitespace. Both preserve case and punctuation. Keep real student text private. Only publish measured results with timestamped evidence under `docs/evidence/`.
