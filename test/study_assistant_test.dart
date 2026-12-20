import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:neuro_script/features/common/read_aloud.dart';
import 'package:neuro_script/features/common/dictation.dart';
import 'package:neuro_script/services/pocket_tutor.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:neuro_script/core/app_config.dart';
import 'package:neuro_script/core/models/profile_type.dart';
import 'package:neuro_script/data/models/lesson_model.dart';
import 'package:neuro_script/data/repositories/repository_interfaces.dart';
import 'package:neuro_script/features/lesson/study_assistant.dart';
import 'package:neuro_script/features/providers.dart';
import 'package:neuro_script/services/leitner_scheduler.dart';
import 'package:neuro_script/services/proxy_service.dart';

const config = AppConfig(
  proxyBaseUrl: 'https://example.invalid',
  apiKey: 'fixture',
);
const card = FlashcardModel(
  id: 'root',
  question: 'What do roots absorb?',
  answer: 'Water',
  sourceLines: [1],
  chunks: ['Water'],
);
const lesson = LessonModel(
  schemaVersion: 1,
  title: 'Plants',
  meta: LessonMeta(profile: 'ADHD', source: 'seed', promptVersion: 'v1'),
  conceptMap: ConceptMapModel(nodes: [], edges: []),
  flashcards: [card],
  rawNotes: 'Roots absorb water.',
);

class _Review extends Fake implements ReviewRepository {
  final choices = <String, bool>{};
  @override
  Future<void> recordCardResult({
    required String cardId,
    required bool wasCorrect,
  }) async {
    choices[cardId] = wasCorrect;
  }
}

void main() {
  testWidgets('Dictated answer stays editable until the student sends it', (
    tester,
  ) async {
    const channel = MethodChannel('plugin.csdcorp.com/speech_to_text');
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'initialize' || call.method == 'listen') return true;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final input = TextEditingController(text: 'Roots');
    addTearDown(input.dispose);
    final states = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Dictation(input, language: 'English', onActive: states.add),
        ),
      ),
    );
    expect(calls, isEmpty);
    await tester.tap(find.byTooltip('Speak instead of typing'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('Use mic'));
    await tester.pumpAndSettle();
    expect(calls, contains('listen'));
    Future<void> emit(String name, String value) =>
        messenger.handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(MethodCall(name, value)),
          (_) {},
        );
    await emit('notifyStatus', 'listening');
    await emit(
      'textRecognition',
      jsonEncode({
        'alternates': [
          {'recognizedWords': 'absorb water', 'confidence': 0.9},
        ],
        'resultType': 2,
      }),
    );
    await emit('notifyStatus', 'done');
    await tester.pumpAndSettle();
    expect(input.text, 'Roots absorb water');
    expect(states, [true, false]);
    expect(find.byTooltip('Speak instead of typing'), findsOneWidget);
    await tester.pump(const Duration(seconds: 51));
  });

  testWidgets('Read aloud requests speech, pauses and stops on close', (
    tester,
  ) async {
    const channel = MethodChannel('flutter_tts');
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'isLanguageAvailable') return true;
      return 1;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ReadAloud('Short passage'))),
    );
    await tester.tap(find.byTooltip('Read aloud'));
    await tester.pumpAndSettle();
    expect(calls, contains('speak'));
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(calls.last, 'stop');
    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    expect(calls.last, 'speak');
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(calls.last, 'stop');
  });

  test('Long passages advance without splitting a surrogate pair', () {
    final text = 'a' * 259 + String.fromCharCode(0x1f33f) + ' plant ' * 90;
    expect(passageEnd(text, 0), 259);
    int i = 0;
    while (i < text.length) {
      final next = passageEnd(text, i);
      expect(next, greaterThan(i));
      expect(next - i, lessThanOrEqualTo(260));
      i = next;
    }
    expect(i, text.length);
  });
  test('Local model cannot inject new content into the result', () {
    const lines = ['Roots absorb water.', ''];
    expect(PocketTutor.selectLine('1', lines), 1);
    for (final output in ['0', '3', '-1', '2', '1. invented text']) {
      expect(PocketTutor.selectLine(output, lines), isNull);
    }
  });
  for (final profile in ProfileType.values) {
    testWidgets(
      'Large text with reduced motion on a narrow screen: ${profile.name}',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              activeProfileProvider.overrideWith((ref) async => profile),
              appConfigProvider.overrideWithValue(config),
              proxyServiceProvider.overrideWith(
                (ref) async => ProxyService(config: config),
              ),
            ],
            child: MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 640),
                  textScaler: TextScaler.linear(2),
                  disableAnimations: true,
                ),
                child: StudyAssistant(
                  lesson: lesson,
                  items: [
                    FlashcardReviewItem(
                      card: card,
                      progress: ReviewItem(
                        cardId: 'root',
                        box: 1,
                        intervalDays: 1,
                        nextReviewDate: DateTime.now(),
                      ),
                      rawNoteLines: const ['Roots absorb water.'],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byTooltip('Take a break'), findsOneWidget);
        expect(find.byTooltip('Speak instead of typing'), findsOneWidget);
        await tester.tap(find.byTooltip('Take a break'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Resume when ready'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Tutor waits for consent, keeps context, and supports self-paced practice',
    (tester) async {
      final review = _Review();
      final requests = <Map<String, dynamic>>[];
      final client = ProxyService(
        config: config,
        httpClient: MockClient((req) async {
          requests.add(jsonDecode(req.body) as Map<String, dynamic>);
          return http.Response(
            jsonEncode({
              'text': 'Roots take up water.',
              'result': 'answer',
              'sourceLines': [1],
            }),
            200,
          );
        }),
      );
      addTearDown(client.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(config),
            activeProfileProvider.overrideWith((ref) async => ProfileType.adhd),
            reviewRepositoryProvider.overrideWithValue(review),
            proxyServiceProvider.overrideWith((ref) async => client),
          ],
          child: MaterialApp(
            home: StudyAssistant(
              lesson: lesson,
              items: [
                FlashcardReviewItem(
                  card: card,
                  progress: ReviewItem(
                    cardId: 'root',
                    box: 1,
                    intervalDays: 1,
                    nextReviewDate: DateTime.now(),
                  ),
                  rawNoteLines: const ['Roots absorb water.'],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Small steps · Auto'), findsOneWidget);
      await tester.tap(find.byTooltip('Speak instead of typing'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Type instead'));
      await tester.pumpAndSettle();
      Future<void> ask(String text) async {
        await tester.enterText(find.byType(TextField), text);
        await tester.tap(find.byTooltip('Send question'));
        await tester.pumpAndSettle();
      }

      await ask('What do roots do?');
      expect(requests, isEmpty);
      await tester.tap(find.text('Allow and send'));
      await tester.pumpAndSettle();
      expect(find.text('Roots take up water.'), findsOneWidget);
      await ask('Say that again');
      expect(requests, hasLength(2));
      expect(jsonEncode(requests), isNot(contains('ADHD')));
      expect((requests.last['tutor'] as Map)['history'], hasLength(2));
      await tester.drag(find.byType(ListView), const Offset(0, 900));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Practise ·'));
      await tester.pumpAndSettle();
      expect(find.text(card.question), findsOneWidget);
      expect(find.text('Water'), findsNothing);
      await tester.ensureVisible(find.text('Show answer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show answer'));
      await tester.pumpAndSettle();
      expect(find.text('Water'), findsOneWidget);
      Future<void> choose(String text) async {
        await tester.scrollUntilVisible(
          find.text(text),
          150,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      await choose('Revisit sooner');
      expect(review.choices, {'root': false});
      await choose('Wording was unclear');
      await choose('Start another round');
      expect(find.text('Literal · Auto'), findsOneWidget);
      expect(requests, hasLength(2));
    },
  );
  test('Invalid tutor evidence is rejected', () async {
    final client = ProxyService(
      config: config,
      httpClient: MockClient(
        (req) async => http.Response(
          '{"text":"Test","result":"answer","sourceLines":[2]}',
          200,
        ),
      ),
    );
    addTearDown(client.close);
    await expectLater(
      client.teach(
        lines: ['One'],
        action: 'ask',
        message: 'Why?',
        question: '',
        history: [],
        style: 'Literal',
        language: 'Auto',
      ),
      throwsFormatException,
    );
  });
}
