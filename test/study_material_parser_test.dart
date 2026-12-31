// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: test/study_material_parser_test.dart
//
// Checks deterministic parsing of assistant replies into flashcards, quizzes
// and mind maps. Parsing must not add facts: output comes from reply text only.
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/services/study_material_parser.dart';

const _reply = '''
## Big picture
Plants make food from sunlight.

## Mind map
- Photosynthesis
  - Sunlight
    - Chlorophyll
  - Water
  - Carbon dioxide

## Check yourself
1. What is photosynthesis?
2. What gas do plants release?
3. What captures light?

**Answers**
1. The process plants use to make food from sunlight.
2. Oxygen.
3. Chlorophyll.

## Flashcards
- **Q:** What is chlorophyll?
  **A:** The green pigment that captures light.
- **Q:** What is photosynthesis?
  **A:** How plants make food from sunlight.
- **Q:** What is chlorophyll?
  **A:** Duplicate question should be removed.
''';

void main() {
  test('parseStudyMaterial extracts all three study tools', () {
    final parsed = parseStudyMaterial(_reply);
    expect(parsed.hasFlashcards, isTrue);
    expect(parsed.hasQuiz, isTrue);
    expect(parsed.hasMindMap, isTrue);
    expect(parsed.flashcards.length, 2);
    expect(parsed.flashcards.first.question, 'What is chlorophyll?');
    expect(
      parsed.flashcards.first.answer,
      'The green pigment that captures light.',
    );
    expect(parsed.quiz.length, 3);
    expect(parsed.quiz.first.question, 'What is photosynthesis?');
    expect(parsed.quiz.first.answer, contains('plants use to make food'));
    expect(parsed.mindMap!.text, 'Photosynthesis');
    expect(parsed.mindMap!.children.map((c) => c.text), [
      'Sunlight',
      'Water',
      'Carbon dioxide',
    ]);
    expect(parsed.mindMap!.children.first.children.single.text, 'Chlorophyll');
  });

  test('works with Roman Urdu and Urdu flashcard labels', () {
    final roman = parseStudyMaterial('''
## Flashcards
- **Sawal:** Chlorophyll kya hai?
  **Jawab:** Pattaon ka sabz rang.
''');
    expect(roman.flashcards.single.question, 'Chlorophyll kya hai?');
    expect(roman.flashcards.single.answer, 'Pattaon ka sabz rang.');

    final urdu = parseStudyMaterial('''
## Flashcards
- **سوال:** روشنی کیا ہے؟
  **جواب:** وہ توانائی جو سورج سے آتی ہے۔
''');
    expect(urdu.flashcards.single.question, contains('روشنی'));
    expect(urdu.flashcards.single.answer, contains('سورج'));
  });

  test('plain chat without sections gives empty material', () {
    final parsed = parseStudyMaterial(
      'A normal short answer with no sections.',
    );
    expect(parsed.isEmpty, isTrue);
  });

  test('flattenMindMap gives a linear outline for screen readers', () {
    final map = MindMapNode('Root', [
      MindMapNode('A', [MindMapNode('A1')]),
      MindMapNode('B'),
    ]);
    final flat = flattenMindMap(map);
    expect(flat.map((n) => '${n.depth}:${n.text}'), [
      '0:Root',
      '1:A',
      '2:A1',
      '1:B',
    ]);
  });

  test('answerLooksCorrect uses simple word overlap, not a real grade', () {
    expect(
      answerLooksCorrect(
        'plants make food from sunlight',
        'The process plants use to make food from sunlight.',
      ),
      isTrue,
    );
    expect(answerLooksCorrect('oxygen', 'Chlorophyll.'), isFalse);
    expect(answerLooksCorrect('', 'Oxygen'), isFalse);
  });
}
