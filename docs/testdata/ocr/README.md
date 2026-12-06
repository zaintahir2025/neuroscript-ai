# OCR Text Fixture Notes

`dataset.json` contains two records with subject and reference text lines. It has no scanned page images and is not an empirical OCR benchmark dataset. The current Flutter tests verify CER/WER calculation helpers separately; they do not compare ML Kit output against these records or measure handwriting accuracy.

- `note_001`: Photosynthesis reference text.
- `note_002`: Computer science/algorithm reference text.

The `lighting`, `paper`, and `authorId` fields are descriptive fixture metadata. They do not establish that a physical sample was captured under those conditions. Real handwriting image samples and CER/WER results are **NOT MEASURED YET**.
