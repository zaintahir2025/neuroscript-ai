import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/core/app_config.dart';
import 'package:neuro_script/core/document_hash.dart';
import 'package:neuro_script/data/database/database.dart';
import 'package:neuro_script/data/models/ocr_models.dart';
import 'package:neuro_script/data/repositories/app_repositories.dart';
import 'package:neuro_script/services/proxy_service.dart';

void main() {
  // Explicit opt-in only. Uses synthetic OCR text and the configured HTTPS proxy.
  if (!const bool.fromEnvironment('TEST_LIVE_GEMINI')) return;
  test('Plant scan transcript through Gemini, storage and review queue', () async {
    final config = AppConfig.fromEnvironment();
    expect(Uri.parse(config.proxyBaseUrl).scheme, 'https');
    final client = ProxyService(config: config);
    addTearDown(client.close);
    const transcript = [
      'Plant biology',
      'Roots take in water from the soil.',
      'Stems transport water to leaves.',
      'Leaves absorb sunlight using chlorophyll.',
      'Plants make sugars through photosynthesis.',
    ];
    final lines = [
      for (final (i, line) in transcript.indexed)
        OcrLine(lineNumber: i + 1, text: line),
    ];
    final text = lines.map((l) => l.text).join('\n');
    final hash = DocumentHash.compute(text);
    final lesson = await client.generateLesson(
      noteHash: hash,
      ocrLines: lines,
      profileName: 'ADHD',
    );
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final note = await AppNoteRepository(db)
        .saveNote(rawOcrText: text, documentHash: hash);
    final repo = AppLessonRepository(db);
    final id = await repo.saveLesson(noteId: note, lesson: lesson);
    final saved = await repo.getLessonById(id);
    expect(saved!.meta.source, 'cloud');
    expect(saved.flashcards, isNotEmpty);
    expect(saved.conceptMap.nodes, isNotEmpty);
    expect(saved.conceptMap.edges, isNotEmpty);
    final queue = await AppReviewRepository(db).getReviewItemsForLesson(id);
    expect(queue, hasLength(saved.flashcards.length));
    for (final item in queue) {
      expect(item.card.question.trim(), isNotEmpty);
      expect(item.card.answer.trim(), isNotEmpty);
      expect(item.card.sourceLines, isNotEmpty);
    }
    // Only the fixed, synthetic lesson above is used for this opt-in run.
    // ignore: avoid_print
    print(
      'Cloud: ${saved.flashcards.length} cards, ${saved.conceptMap.nodes.length} nodes, ${queue.length} review items.',
    );
    Future<({String text, String result, List<int> sources})> turn(
      String action,
      String message,
      String expected, {
      String question = '',
      List<String> history = const [],
    }) async {
      final reply = await client.teach(
        lines: transcript,
        action: action,
        message: message,
        question: question,
        history: history,
        style: 'Small steps',
        language: 'Roman Urdu',
      );
      // ignore: avoid_print
      print('$action ${reply.result} ${reply.sources} ${reply.text}');
      expect(reply.result, expected);
      return reply;
    }

    const prompt = 'Roots kya karti hain?';
    const question = 'What do roots take in from soil?';
    final first = await turn('ask', prompt, 'answer');
    expect(first.sources, contains(2));
    final follow = await turn(
      'ask',
      'Woh yeh kahan se leti hain?',
      'answer',
      history: ['Student: $prompt', 'Tutor: ${first.text}'],
    );
    expect(follow.sources, contains(2));
    final clue = await turn(
      'hint',
      'Give me a clue',
      'answer',
      question: question,
    );
    expect(clue.sources, contains(2));
    final correct = await turn('grade', 'Pani', 'correct', question: question);
    expect(correct.sources, contains(2));
    final retry = await turn('grade', 'Sunlight', 'retry', question: question);
    for (final response in [retry, clue]) {
      expect(
        response.text.toLowerCase(),
        isNot(matches(RegExp('water|paani|pani'))),
      );
    }
    await turn('ask', 'What is the capital of France?', 'unsupported');
    printOnFailure(
      'Check the local proxy log for the provider request status.',
    );
  }, timeout: const Timeout(Duration(seconds: 410)));
}
