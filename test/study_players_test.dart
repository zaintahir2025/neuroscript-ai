// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: test/study_players_test.dart
//
// Widget checks for interactive flashcards, quiz and mind map views. They run
// with plain widget data, so no device or network is needed.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/core/models/profile_type.dart';
import 'package:neuro_script/core/theme/app_theme.dart';
import 'package:neuro_script/features/library/study_players.dart';
import 'package:neuro_script/services/study_material_parser.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.getTheme(ProfileType.general),
  home: Scaffold(body: child),
);

void main() {
  testWidgets('flashcard answer stays hidden until Show answer is tapped', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const FlashcardPlayer(
          items: [
            FlashcardItem(
              question: 'What is chlorophyll?',
              answer: 'The green pigment in leaves.',
            ),
            FlashcardItem(question: 'What is water?', answer: 'H2O.'),
          ],
        ),
      ),
    );
    expect(find.text('What is chlorophyll?'), findsOneWidget);
    expect(find.text('The green pigment in leaves.'), findsNothing);
    expect(find.text('Card 1 of 2'), findsOneWidget);

    await tester.tap(find.text('Show answer'));
    await tester.pump();
    expect(find.text('The green pigment in leaves.'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text('What is water?'), findsOneWidget);
    expect(find.text('Card 2 of 2'), findsOneWidget);
    expect(find.text('H2O.'), findsNothing);
  });

  testWidgets('quiz shows the model answer only after an attempt', (
    tester,
  ) async {
    int? reportedCorrect;
    int? reportedTotal;
    await tester.pumpWidget(
      _wrap(
        QuizPlayer(
          items: const [
            QuizQuestion(
              question: 'Which gas do plants release?',
              answer: 'Oxygen',
            ),
          ],
          onFinished: (correct, total) async {
            reportedCorrect = correct;
            reportedTotal = total;
          },
        ),
      ),
    );
    expect(find.text('Oxygen'), findsNothing);
    await tester.enterText(find.byType(TextField), 'oxygen');
    await tester.tap(find.text('Check answer'));
    await tester.pump();
    expect(find.text('Model answer'), findsOneWidget);
    expect(find.text('Oxygen'), findsOneWidget);

    await tester.tap(find.text('I got it right'));
    await tester.pumpAndSettle();
    expect(find.text('Quiz finished'), findsOneWidget);
    expect(find.textContaining('1 of 1'), findsOneWidget);
    expect(reportedCorrect, 1);
    expect(reportedTotal, 1);
  });

  testWidgets('mind map has an accessible linear outline', (tester) async {
    final root = MindMapNode('Photosynthesis', [
      MindMapNode('Sunlight'),
      MindMapNode('Water'),
    ]);
    await tester.pumpWidget(_wrap(MindMapView(root: root)));
    expect(find.text('Photosynthesis'), findsOneWidget);
    await tester.tap(find.text('Outline'));
    await tester.pumpAndSettle();
    expect(find.text('Sunlight'), findsOneWidget);
    expect(find.text('Water'), findsOneWidget);
  });
}
