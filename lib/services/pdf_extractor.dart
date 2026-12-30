// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/pdf_extractor.dart
//
// Extracts text from a PDF chosen by the student. Works on the device. Scanned
// PDFs with only images may return little or no text; the app tells the student
// when that happens.
// ============================================================================

import 'dart:typed_data';

import 'package:syncfusion_flutter_pdf/pdf.dart';

class PdfExtractResult {
  const PdfExtractResult({required this.text, required this.pageCount});
  final String text;
  final int pageCount;
}

class PdfExtractor {
  const PdfExtractor();

  PdfExtractResult extract(Uint8List bytes) {
    final document = PdfDocument(inputBytes: bytes);
    try {
      final buffer = StringBuffer();
      for (var i = 0; i < document.pages.count; i++) {
        final text = PdfTextExtractor(document)
            .extractText(startPageIndex: i, endPageIndex: i);
        if (text.trim().isNotEmpty) {
          if (document.pages.count > 1) buffer.writeln('--- Page ${i + 1} ---');
          buffer.writeln(text.trim());
        }
      }
      return PdfExtractResult(
        text: buffer.toString().trim(),
        pageCount: document.pages.count,
      );
    } finally {
      document.dispose();
    }
  }
}
