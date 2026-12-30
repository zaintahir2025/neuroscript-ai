// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/image_text_ocr.dart
//
// Reads text from a photo of notes on the device with Google ML Kit.
// ============================================================================

import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class ImageTextOcr {
  const ImageTextOcr();

  Future<String> extractFromFile(String path) async {
    final recognizer = TextRecognizer();
    try {
      final result = await recognizer.processImage(
        InputImage.fromFile(File(path)),
      );
      final buffer = StringBuffer();
      for (final block in result.blocks) {
        for (final line in block.lines) {
          final text = line.text.trim();
          if (text.isNotEmpty) buffer.writeln(text);
        }
      }
      return buffer.toString().trim();
    } finally {
      await recognizer.close();
    }
  }
}
