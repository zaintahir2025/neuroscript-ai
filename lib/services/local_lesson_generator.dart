// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: lib/services/local_lesson_generator.dart
//
// Description:
//   Deterministic, offline rule-based lesson generator for Milestone 3.
//   Mirrors the server-side MockLessonGenerator rules so learners can
//   generate and preview flashcards and concept maps locally from confirmed
//   OCR lines without requiring an external AI provider or network connection.
// ============================================================================

import '../data/models/lesson_model.dart';
import '../data/models/ocr_models.dart';

/// Generates a deterministic rule-based [LessonModel] (flashcards and concept
/// map) from 1-based [OcrLine] entries.
class LocalLessonGenerator {
  const LocalLessonGenerator();

  /// Builds a [LessonModel] from [ocrLines] for the given [profileName].
  ///
  /// Throws an [ArgumentError] if [ocrLines] contains no non-empty lines.
  LessonModel generate({
    required List<OcrLine> ocrLines,
    required String profileName,
  }) {
    final cleanLines = ocrLines
        .map((line) => (lineNumber: line.lineNumber, text: line.text.trim()))
        .where((line) => line.text.isNotEmpty)
        .toList();

    if (cleanLines.isEmpty) {
      throw ArgumentError('No OCR lines were provided for lesson generation.');
    }

    final firstLine = cleanLines.first.text;
    var title = firstLine.length > 40
        ? '${firstLine.substring(0, 37)}...'
        : firstLine;
    if (title.length > 1 && (title.endsWith(':') || title.endsWith('.'))) {
      title = title.substring(0, title.length - 1);
    }

    final flashcards = <FlashcardModel>[];
    final nodes = <ConceptNodeModel>[];
    final edges = <ConceptEdgeModel>[];

    for (final item in cleanLines) {
      final lineNum = item.lineNumber;
      final lineText = item.text;

      String question;
      String answer;

      final colonIdx = lineText.indexOf(':');
      final dashIdx = lineText.indexOf(' - ');
      if (colonIdx != -1) {
        final term = lineText.substring(0, colonIdx).trim();
        question = 'What is $term?';
        answer = lineText.substring(colonIdx + 1).trim();
      } else if (dashIdx != -1) {
        final term = lineText.substring(0, dashIdx).trim();
        question = 'What defines $term?';
        answer = lineText.substring(dashIdx + 3).trim();
      } else {
        question =
            'Explain the concept from line $lineNum: ${_truncate(lineText, 35)}';
        answer = lineText;
      }

      if (answer.isEmpty || lineText.startsWith(':')) {
        question = 'What does line $lineNum say?';
        answer = lineText;
      }

      flashcards.add(
        FlashcardModel(
          id: 'c$lineNum',
          question: question,
          answer: answer,
          sourceLines: [lineNum],
          chunks: [question, answer],
        ),
      );

      final nodeLabel = lineText.length > 28
          ? '${lineText.substring(0, 25)}...'
          : lineText;
      nodes.add(
        ConceptNodeModel(
          id: 'n$lineNum',
          label: nodeLabel,
          sourceLines: [lineNum],
        ),
      );
    }

    for (var i = 0; i < nodes.length - 1; i++) {
      edges.add(
        ConceptEdgeModel(
          from: nodes[i].id,
          to: nodes[i + 1].id,
          label: 'next in notes',
        ),
      );
    }

    final verificationQuestion = VerificationQuestionModel(
      question:
          'Based on line ${cleanLines.first.lineNumber}, what is the main topic introduced?',
      sourceLines: [cleanLines.first.lineNumber],
    );

    return LessonModel(
      schemaVersion: 1,
      title: title,
      meta: LessonMeta(
        profile: profileName,
        source: 'device',
        promptVersion: 'v1',
      ),
      conceptMap: ConceptMapModel(nodes: nodes, edges: edges),
      flashcards: flashcards,
      rawNotes: ocrLines.map((l) => l.text).join('\n'),
      verificationQuestion: verificationQuestion,
    );
  }

  static String _truncate(String value, int max) =>
      value.length <= max ? value : '${value.substring(0, max)}...';
}
