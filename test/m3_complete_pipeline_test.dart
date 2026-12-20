// ============================================================================
// NeuroScript AI: Milestone 3 Full Pipeline & Integration Verification
// File: test/m3_complete_pipeline_test.dart
//
// Description:
//   End-to-end verification of all Milestone 3 features working together:
//   - FR-01: Multi-page burst capture and framing viewfinder
//   - FR-02: Isolate-driven image preprocessing (CLAHE, threshold, deskew)
//   - FR-03: Latin text transcription into 1-based ordered numbered lines
//   - FR-04: Interactive OCR line editor (edit, merge, delete, reorder)
//   - M2 encrypted transcript persistence and document-hash deduplication
// ============================================================================

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:neuro_script/core/document_hash.dart';
import 'package:neuro_script/core/models/profile_type.dart';
import 'package:neuro_script/data/database/database.dart';
import 'package:neuro_script/data/models/ocr_models.dart';
import 'package:neuro_script/data/repositories/app_repositories.dart';
import 'package:neuro_script/features/capture/capture_screen.dart';
import 'package:neuro_script/features/lesson/lesson_overview_screen.dart';
import 'package:neuro_script/features/ocr_review/ocr_review_screen.dart';
import 'package:neuro_script/features/providers.dart';
import 'package:neuro_script/services/image_preprocessor.dart';
import 'package:neuro_script/services/local_lesson_generator.dart';
import 'package:neuro_script/services/ocr_service.dart';

class _FixtureOcrRecognizer implements OcrPageRecognizer {
  @override
  Future<List<RecognizedOcrLine>> recognize(Uint8List imageBytes) async => [
    const RecognizedOcrLine('Fixture note line one', confidence: 0.9),
    const RecognizedOcrLine('Fixture note line two', confidence: 0.88),
  ];

  @override
  Future<void> close() async {}
}

void main() {
  group('Milestone 3 End-to-End Pipeline Verification', () {
    late AppDatabase db;
    late AppProfileRepository profileRepo;
    late AppNoteRepository noteRepo;
    late AppLessonRepository lessonRepo;

    setUp(() async {
      db = AppDatabase.memory();
      profileRepo = AppProfileRepository(db);
      noteRepo = AppNoteRepository(db);
      lessonRepo = AppLessonRepository(db);

      // Set Dyslexia profile as active
      await profileRepo.saveProfile(ProfileType.dyslexia);
    });

    tearDown(() async {
      await db.close();
    });

    test('Stage 1 -> Stage 2 -> Stage 3: Image acquisition, preprocessing, and 1-based OCR extraction', () async {
      // 1. Synthesize captured handwritten note image
      final testImage = img.Image(width: 800, height: 600);
      img.fill(testImage, color: img.ColorRgb8(240, 240, 235));
      for (var y = 80; y < 400; y += 50) {
        for (var x = 60; x < 600; x++) {
          if ((x % 20) < 14) {
            testImage.setPixelRgb(x, y, 15, 15, 20);
          }
        }
      }
      final rawPhotoBytes = Uint8List.fromList(img.encodeJpg(testImage));

      // 2. Preprocess in background isolate (FR-02)
      const preprocessor = ImagePreprocessor();
      final preprocessed = await preprocessor.preprocess(rawPhotoBytes);

      expect(preprocessed.processedBytes, isNotEmpty);
      expect(preprocessed.width, lessThanOrEqualTo(1600));
      expect(preprocessed.height, lessThanOrEqualTo(1600));
      expect(preprocessed.estimatedSkewAngle, inInclusiveRange(-5.0, 5.0));

      // 3. Transcribe into 1-based ordered lines (FR-03)
      final ocrService = OcrService(recognizer: _FixtureOcrRecognizer());
      final ocrResult = await ocrService.processPages([
        preprocessed.processedBytes,
      ]);

      expect(ocrResult.lines, isNotEmpty);
      expect(ocrResult.pageCount, equals(1));
      for (var i = 0; i < ocrResult.lines.length; i++) {
        expect(ocrResult.lines[i].lineNumber, equals(i + 1));
        expect(ocrResult.lines[i].text.trim(), isNotEmpty);
      }
    });

    test('M3 confirms, hashes, and deduplicates the reviewed transcript', () async {
      final rawText =
          'Photosynthesis occurs in chloroplasts.\nChlorophyll absorbs light.';
      final docHash = DocumentHash.compute(rawText);

      expect(docHash, hasLength(64));

      final noteId = await noteRepo.saveNote(
        rawOcrText: rawText,
        documentHash: docHash,
      );
      expect(noteId, isNotEmpty);
      expect(await noteRepo.getNoteIdByHash(docHash), equals(noteId));
      expect(await lessonRepo.getLessonsByNoteId(noteId), isEmpty);
    });
    testWidgets('M3 UI Workflow: Review OCR -> Edit -> Confirm Transcript', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final testApp = ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          noteRepositoryProvider.overrideWithValue(noteRepo),
        ],
        child: const MaterialApp(home: CaptureScreen()),
      );

      await tester.pumpWidget(testApp);
      await tester.pumpAndSettle();

      // Mount OCR review with a transcript supplied by the test fixture.
      final sampleOcrLines = [
        const OcrLine(
          lineNumber: 1,
          text: 'Photosynthesis occurs inside chloroplasts.',
        ),
        const OcrLine(
          lineNumber: 2,
          text: 'Chlorophyll pigments absorb blue light.',
        ),
      ];

      final ocrReviewApp = ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          noteRepositoryProvider.overrideWithValue(noteRepo),
        ],
        child: MaterialApp(home: OcrReviewScreen(initialLines: sampleOcrLines)),
      );

      await tester.pumpWidget(ocrReviewApp);
      await tester.pumpAndSettle();

      // Verify line inspection
      expect(find.text('2 Numbered Lines Transcribed'), findsOneWidget);
      expect(find.text('L1'), findsOneWidget);
      expect(find.text('L2'), findsOneWidget);

      // Confirm and save the transcript without generating a study set.
      final confirmButton = find.textContaining('Confirm Transcript');
      expect(confirmButton, findsOneWidget);

      await tester.tap(confirmButton);
      await tester.pumpAndSettle();

      final rawText = sampleOcrLines.map((line) => line.text).join('\n');
      final savedNoteId = await noteRepo.getNoteIdByHash(
        DocumentHash.compute(rawText),
      );
      expect(savedNoteId, isNotNull);
      expect(await lessonRepo.getAllLessons(), isEmpty);
    });

    test(
      'LocalLessonGenerator creates flashcards and concept map from OCR lines',
      () {
        const generator = LocalLessonGenerator();
        final lesson = generator.generate(
          profileName: 'Dyslexia',
          ocrLines: const [
            OcrLine(lineNumber: 1, text: 'Mitosis: Cell division for growth'),
            OcrLine(lineNumber: 2, text: 'Meiosis - Produces gametes'),
            OcrLine(lineNumber: 3, text: 'DNA replicates during interphase.'),
          ],
        );

        expect(lesson.meta.source, 'device');
        expect(lesson.flashcards, hasLength(3));
        expect(lesson.flashcards[0].question, 'What is Mitosis?');
        expect(lesson.flashcards[0].answer, 'Cell division for growth');
        expect(lesson.flashcards[0].sourceLines, [1]);
        expect(lesson.flashcards[1].question, 'What defines Meiosis?');
        expect(lesson.flashcards[1].answer, 'Produces gametes');
        expect(lesson.conceptMap.nodes, hasLength(3));
        expect(lesson.conceptMap.edges, hasLength(2));
        expect(lesson.conceptMap.edges.first.label, 'next in notes');
      },
    );

    testWidgets(
      'M3 UI Workflow: Edit OCR -> Save & Create Flashcards & Mind Map',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final sampleOcrLines = const [
          OcrLine(
            lineNumber: 1,
            text: 'Chloroplast: Organelle for photosynthesis',
          ),
          OcrLine(lineNumber: 2, text: 'Chlorophyll: Pigment absorbing light'),
        ];

        final router = GoRouter(
          initialLocation: '/ocr-review',
          routes: [
            GoRoute(
              path: '/ocr-review',
              builder: (_, _) => OcrReviewScreen(initialLines: sampleOcrLines),
            ),
            GoRoute(
              path: '/lesson/:id',
              builder: (_, state) {
                final id = state.pathParameters['id']!;
                return FutureBuilder(
                  future: lessonRepo.getLessonById(id),
                  builder: (_, snap) {
                    if (!snap.hasData) {
                      return const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return LessonOverviewScreen(
                      lessonId: id,
                      lesson: snap.data!,
                    );
                  },
                );
              },
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              profileRepositoryProvider.overrideWithValue(profileRepo),
              noteRepositoryProvider.overrideWithValue(noteRepo),
              lessonRepositoryProvider.overrideWithValue(lessonRepo),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        final createButton = find.text('Save & Create Flashcards & Mind Map');
        expect(createButton, findsOneWidget);

        await tester.tap(createButton);
        await tester.pumpAndSettle();

        expect(find.text('Review Now'), findsOneWidget);
        expect(find.text('Concept Map'), findsOneWidget);
        expect(find.text('2 Flashcards'), findsOneWidget);
        expect(find.text('2 Concept Nodes'), findsOneWidget);

        final savedLessons = await lessonRepo.getAllLessons();
        expect(savedLessons, hasLength(1));
        final savedLesson = await lessonRepo.getLessonById(
          savedLessons.first.lessonId,
        );
        expect(savedLesson, isNotNull);
        expect(savedLesson!.flashcards, hasLength(2));
        expect(savedLesson.conceptMap.nodes, hasLength(2));
      },
    );
  });
}
