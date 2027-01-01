// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/data/repositories/study_repository.dart
//
// Encrypted local storage for notes and saved study sets. Every record has an
// owner id so a signed-in account and the local guest stay separate.
// ============================================================================

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../services/study_material_parser.dart';
import '../database/database.dart';

class Note {
  const Note({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.content,
    required this.source,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String ownerId;
  final String title;
  final String content;
  final String source;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class StudySet {
  const StudySet({
    required this.id,
    required this.ownerId,
    required this.type,
    required this.title,
    required this.payload,
    required this.source,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String ownerId;

  /// 'flashcards', 'quiz' or 'mindmap'.
  final String type;
  final String title;
  final Map<String, dynamic> payload;
  final String source;
  final DateTime createdAt;
  final DateTime updatedAt;

  List<FlashcardItem> get flashcards => [
    for (final item in (payload['cards'] as List? ?? const []))
      if (item is Map<String, dynamic>) FlashcardItem.fromJson(item),
  ];

  List<QuizQuestion> get quiz => [
    for (final item in (payload['questions'] as List? ?? const []))
      if (item is Map<String, dynamic>) QuizQuestion.fromJson(item),
  ];

  MindMapNode? get mindMap {
    final map = payload['map'];
    if (map is Map<String, dynamic>) return MindMapNode.fromJson(map);
    return null;
  }
}

class StudyRepository {
  StudyRepository(this.db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase db;
  final Uuid _uuid;

  Future<List<Note>> listNotes(String ownerId) async {
    final rows =
        await (db.select(db.notes)
              ..where((t) => t.ownerId.equals(ownerId) & t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
            .get();
    return [
      for (final row in rows)
        Note(
          id: row.noteId,
          ownerId: row.ownerId,
          title: row.title,
          content: row.content,
          source: row.source,
          createdAt: row.createdAt,
          updatedAt: row.updatedAt,
        ),
    ];
  }

  Future<Note?> getNote(String noteId, String ownerId) async {
    final row =
        await (db.select(db.notes)..where(
              (t) =>
                  t.noteId.equals(noteId) &
                  t.ownerId.equals(ownerId) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    return Note(
      id: row.noteId,
      ownerId: row.ownerId,
      title: row.title,
      content: row.content,
      source: row.source,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  Future<String> saveNote({
    String? noteId,
    required String ownerId,
    required String title,
    required String content,
    String source = 'typed',
  }) async {
    final now = DateTime.now();
    final id = noteId ?? _uuid.v4();
    final existing = await (db.select(
      db.notes,
    )..where((t) => t.noteId.equals(id))).getSingleOrNull();
    if (existing == null) {
      await db
          .into(db.notes)
          .insert(
            NotesCompanion.insert(
              noteId: id,
              ownerId: Value(ownerId),
              title: Value(
                title.trim().isEmpty ? 'Untitled note' : title.trim(),
              ),
              content: content,
              source: Value(source),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    } else {
      if (existing.ownerId != ownerId) {
        throw StateError('This note belongs to another account.');
      }
      await (db.update(db.notes)..where((t) => t.noteId.equals(id))).write(
        NotesCompanion(
          title: Value(title.trim().isEmpty ? 'Untitled note' : title.trim()),
          content: Value(content),
          source: Value(source),
          updatedAt: Value(now),
          deletedAt: const Value(null),
        ),
      );
    }
    return id;
  }

  Future<void> deleteNote(String noteId, String ownerId) async {
    final now = DateTime.now();
    // Bump updatedAt so the tombstone is picked up by incremental sync.
    await (db.update(db.notes)
          ..where((t) => t.noteId.equals(noteId) & t.ownerId.equals(ownerId)))
        .write(NotesCompanion(deletedAt: Value(now), updatedAt: Value(now)));
  }

  Future<List<StudySet>> listStudySets(String ownerId, {String? type}) async {
    final query = db.select(db.studySets)
      ..where((t) => t.ownerId.equals(ownerId) & t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    if (type != null) query.where((t) => t.type.equals(type));
    final rows = await query.get();
    return [for (final row in rows) _mapSet(row)];
  }

  Future<StudySet?> getStudySet(String setId, String ownerId) async {
    final row =
        await (db.select(db.studySets)..where(
              (t) =>
                  t.setId.equals(setId) &
                  t.ownerId.equals(ownerId) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    return _mapSet(row);
  }

  Future<String> saveStudySet({
    String? setId,
    required String ownerId,
    required String type,
    required String title,
    required Map<String, dynamic> payload,
    String source = 'assistant',
  }) async {
    final now = DateTime.now();
    final id = setId ?? _uuid.v4();
    final existing = await (db.select(
      db.studySets,
    )..where((t) => t.setId.equals(id))).getSingleOrNull();
    final encoded = jsonEncode(payload);
    if (existing == null) {
      await db
          .into(db.studySets)
          .insert(
            StudySetsCompanion.insert(
              setId: id,
              ownerId: Value(ownerId),
              type: type,
              title: Value(title.trim().isEmpty ? 'Study set' : title.trim()),
              payloadJson: Value(encoded),
              source: Value(source),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    } else {
      if (existing.ownerId != ownerId) {
        throw StateError('This study set belongs to another account.');
      }
      await (db.update(db.studySets)..where((t) => t.setId.equals(id))).write(
        StudySetsCompanion(
          title: Value(title.trim().isEmpty ? 'Study set' : title.trim()),
          payloadJson: Value(encoded),
          updatedAt: Value(now),
          deletedAt: const Value(null),
        ),
      );
    }
    return id;
  }

  Future<void> deleteStudySet(String setId, String ownerId) async {
    final now = DateTime.now();
    // Bump updatedAt so the tombstone is picked up by incremental sync.
    await (db.update(
      db.studySets,
    )..where((t) => t.setId.equals(setId) & t.ownerId.equals(ownerId))).write(
      StudySetsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  StudySet _mapSet(StudySetRecord row) {
    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(row.payloadJson);
      payload = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } on Object {
      payload = <String, dynamic>{};
    }
    return StudySet(
      id: row.setId,
      ownerId: row.ownerId,
      type: row.type,
      title: row.title,
      payload: payload,
      source: row.source,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}
