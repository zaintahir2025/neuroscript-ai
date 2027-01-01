// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: test/study_repository_test.dart
//
// Checks local notes and study sets: create, edit, soft delete and owner
// separation between a signed-in account and the local guest.
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/data/database/database.dart';
import 'package:neuro_script/data/repositories/profile_repository.dart';
import 'package:neuro_script/data/repositories/study_repository.dart';

void main() {
  late AppDatabase db;
  late StudyRepository repo;

  setUp(() {
    db = AppDatabase.memory();
    repo = StudyRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('notes can be created, edited, listed and soft deleted', () async {
    final id = await repo.saveNote(
      ownerId: 'local',
      title: 'Biology',
      content: 'Cells are the basic unit of life.',
    );
    var notes = await repo.listNotes('local');
    expect(notes.single.id, id);
    expect(notes.single.title, 'Biology');

    await repo.saveNote(
      noteId: id,
      ownerId: 'local',
      title: 'Biology revision',
      content: 'Cells have a nucleus.',
    );
    notes = await repo.listNotes('local');
    expect(notes.single.title, 'Biology revision');
    expect((await repo.getNote(id, 'local'))!.content, contains('nucleus'));

    await repo.deleteNote(id, 'local');
    expect(await repo.listNotes('local'), isEmpty);
    expect(await repo.getNote(id, 'local'), isNull);
  });

  test('study sets store flashcards, quiz and mind map payloads', () async {
    final cardId = await repo.saveStudySet(
      ownerId: 'local',
      type: 'flashcards',
      title: 'Photosynthesis',
      payload: {
        'cards': [
          {'q': 'What is chlorophyll?', 'a': 'A green pigment.'},
        ],
      },
    );
    final quizId = await repo.saveStudySet(
      ownerId: 'local',
      type: 'quiz',
      title: 'Photosynthesis quiz',
      payload: {
        'questions': [
          {'q': 'What gas is released?', 'a': 'Oxygen'},
        ],
      },
    );
    final mapId = await repo.saveStudySet(
      ownerId: 'local',
      type: 'mindmap',
      title: 'Photosynthesis map',
      payload: {
        'map': {
          'text': 'Photosynthesis',
          'children': [
            {'text': 'Sunlight', 'children': []},
          ],
        },
      },
    );

    final all = await repo.listStudySets('local');
    expect(all.length, 3);
    final cards = await repo.getStudySet(cardId, 'local');
    expect(cards!.flashcards.single.question, 'What is chlorophyll?');
    final quiz = await repo.getStudySet(quizId, 'local');
    expect(quiz!.quiz.single.answer, 'Oxygen');
    final map = await repo.getStudySet(mapId, 'local');
    expect(map!.mindMap!.children.single.text, 'Sunlight');

    await repo.deleteStudySet(cardId, 'local');
    expect((await repo.listStudySets('local')).length, 2);
    expect(await repo.getStudySet(cardId, 'local'), isNull);
  });

  test('soft delete bumps updatedAt so the tombstone syncs', () async {
    final id = await repo.saveNote(
      ownerId: 'local',
      title: 'Cells',
      content: 'Cells',
    );
    await repo.deleteNote(id, 'local');
    final row = await (db.select(
      db.notes,
    )..where((t) => t.noteId.equals(id))).getSingle();
    expect(row.deletedAt, isNotNull);
    expect(row.updatedAt.isBefore(row.deletedAt!), isFalse);

    final setId = await repo.saveStudySet(
      ownerId: 'local',
      type: 'flashcards',
      title: 'Deck',
      payload: const {},
    );
    await repo.deleteStudySet(setId, 'local');
    final setRow = await (db.select(
      db.studySets,
    )..where((t) => t.setId.equals(setId))).getSingle();
    expect(setRow.deletedAt, isNotNull);
    expect(setRow.updatedAt.isBefore(setRow.deletedAt!), isFalse);
  });

  test('accounts and guest data are isolated on the same device', () async {
    await repo.saveNote(ownerId: 'user-a', title: 'A note', content: 'A');
    await repo.saveNote(ownerId: 'user-b', title: 'B note', content: 'B');
    await repo.saveNote(ownerId: 'local', title: 'Guest note', content: 'G');

    expect((await repo.listNotes('user-a')).single.title, 'A note');
    expect((await repo.listNotes('user-b')).single.title, 'B note');
    expect((await repo.listNotes('local')).single.title, 'Guest note');

    final guestNote = (await repo.listNotes('local')).single;
    expect(await repo.getNote(guestNote.id, 'user-a'), isNull);
    await repo.deleteNote(guestNote.id, 'user-a');
    expect((await repo.listNotes('local')).single.id, guestNote.id);
  });

  test(
    'profile repository keeps per-owner account profiles separate',
    () async {
      final profiles = ProfileRepository(db);
      await profiles.saveAccountProfile(
        const AccountProfile(
          ownerId: 'local',
          displayName: 'Guest Learner',
          subjects: ['Maths', 'Biology'],
          educationLevel: 'College',
        ),
      );
      await profiles.saveAccountProfile(
        const AccountProfile(
          ownerId: 'user-a',
          displayName: 'Ayesha',
          educationLevel: 'University',
        ),
      );
      final guest = await profiles.getAccountProfile('local');
      final user = await profiles.getAccountProfile('user-a');
      expect(guest.displayName, 'Guest Learner');
      expect(guest.subjects, ['Maths', 'Biology']);
      expect(user.displayName, 'Ayesha');
      expect(user.subjects, isEmpty);
      expect((await profiles.getAccountProfile('unknown')).displayName, '');
    },
  );
}
