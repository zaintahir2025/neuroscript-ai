// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: test/offline_study_coach_test.dart
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/core/models/profile_type.dart';
import 'package:neuro_script/core/models/reply_language.dart';
import 'package:neuro_script/services/offline_study_coach.dart';

void main() {
  const coach = OfflineStudyCoach();
  const notes = '''
Photosynthesis: the process plants use to make food from sunlight.
First, leaves absorb sunlight with chlorophyll.
Next, the plant takes in water and carbon dioxide.
Then, it makes glucose and releases oxygen.
Chlorophyll - the green pigment that captures light.
''';

  test('breakdown uses fixed section headings from the notes only', () {
    final out = coach.breakdownNotes(
      notes: notes,
      profile: ProfileType.dyslexia,
    );
    expect(out, contains('## Big picture'));
    expect(out, contains('## Key ideas'));
    expect(out, contains('## Step by step'));
    expect(out, contains('## Word help'));
    expect(out, contains('## Mind map'));
    expect(out, contains('## Check yourself'));
    expect(out, contains('## Flashcards'));
    expect(out, contains('## Exam focus'));
    expect(out, contains('Photosynthesis'));
    expect(out, contains('**Chlorophyll**'));
  });

  test('ADHD profile keeps key ideas short', () {
    final out = coach.breakdownNotes(
      notes: notes,
      profile: ProfileType.adhd,
      request: 'Make flashcards',
    );
    expect(out, contains('## Flashcards'));
    expect(out, contains('**Q:**'));
    expect(out, contains('**A:**'));
  });

  test('empty notes give honest guidance instead of invented facts', () {
    final out = coach.breakdownNotes(notes: '   ', profile: ProfileType.autism);
    expect(out, contains('Offline study mode'));
    expect(out, contains('rule-based'));
  });

  test('quote answer only returns lines that match the question', () {
    final out = coach.quoteAnswer(
      notes: notes,
      question: 'What does chlorophyll do?',
    );
    expect(out.toLowerCase(), contains('chlorophyll'));
    expect(
      coach.quoteAnswer(notes: notes, question: 'Who won the football match?'),
      isEmpty,
    );
  });

  test('Roman Urdu breakdown uses Roman Urdu headings', () {
    final out = coach.breakdownNotes(
      notes: notes,
      profile: ProfileType.dyslexia,
      language: ReplyLanguage.romanUrdu,
    );
    expect(out, contains('## Bari tasveer'));
    expect(out, contains('## Ahem khayal'));
    expect(out, contains('## Flashcards'));
    expect(out, contains('**Sawal:**'));
  });

  test('Urdu breakdown uses Urdu script headings', () {
    final out = coach.breakdownNotes(
      notes: notes,
      profile: ProfileType.autism,
      language: ReplyLanguage.urdu,
    );
    expect(out, contains('## بڑی تصویر'));
    expect(out, contains('## اہم خیالات'));
    expect(out, contains('**سوال:**'));
  });

  test('offline guidance follows the reply language', () {
    final out = coach.offlineGuidance(
      ProfileType.adhd,
      language: ReplyLanguage.romanUrdu,
    );
    expect(out, contains('Is build mein online AI set nahi hai'));
  });
}
