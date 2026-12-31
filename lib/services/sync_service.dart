// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/sync_service.dart
//
// Offline-first synchronization with Supabase. Local Drift/SQLite remains the
// source of truth. When the learner is signed in, push pulls profile details,
// accessibility settings, notes, study sets, chat sessions and messages.
// Conflicts use last-write-wins by updated_at; nothing is silently merged
// across accounts because every query is scoped by the signed-in user id.
// ============================================================================

import 'dart:convert';

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/database/database.dart';
import '../data/repositories/profile_repository.dart';

class SyncResult {
  const SyncResult({
    this.pushed = 0,
    this.pulled = 0,
    this.failed = 0,
    this.message = '',
  });

  final int pushed;
  final int pulled;
  final int failed;
  final String message;

  bool get ok => failed == 0;
}

class SyncService {
  SyncService({required this.db, SupabaseClient? client}) : _injected = client;

  final AppDatabase db;
  final SupabaseClient? _injected;

  SupabaseClient? get _client {
    if (_injected != null) return _injected;
    try {
      return Supabase.instance.client;
    } on Object {
      return null;
    }
  }

  bool get isAvailable => _client != null;

  /// Pushes and pulls all supported data for [ownerId]. Only call when signed
  /// in with a valid user id (not 'local').
  Future<SyncResult> syncAll(String ownerId) async {
    final client = _client;
    if (client == null || ownerId == 'local') {
      return const SyncResult(
        message: 'Sign in first to sync your learning data.',
      );
    }
    if (client.auth.currentUser?.id != ownerId) {
      return const SyncResult(message: 'Your session changed. Sign in again.');
    }
    var pushed = 0;
    var pulled = 0;
    var failed = 0;
    Future<void> step(Future<int> Function() action) async {
      try {
        final result = await action();
        if (result >= 0) pushed += result;
      } on Object {
        failed += 1;
      }
    }

    // Pull first so a new device receives remote data before local rows are
    // pushed. Each pull step keeps a newer local row, so conflicts are not
    // silently overwritten.
    await step(() => _pullProfile(client, ownerId));
    await step(() => _pushProfile(client, ownerId));
    await step(() => _pullNotes(client, ownerId));
    await step(() => _pushNotes(client, ownerId));
    await step(() => _pullStudySets(client, ownerId));
    await step(() => _pushStudySets(client, ownerId));
    await step(() => _pullChats(client, ownerId));
    await step(() => _pushChats(client, ownerId));

    return SyncResult(
      pushed: pushed,
      pulled: pulled,
      failed: failed,
      message: failed == 0
          ? 'Sync finished.'
          : 'Sync finished with $failed step(s) failed. Check your network and try again.',
    );
  }

  Future<int> _pushProfile(SupabaseClient client, String ownerId) async {
    final local = await ProfileRepository(db).getAccountProfile(ownerId);
    final now = DateTime.now().toUtc().toIso8601String();
    await client.from('profiles').upsert({
      'id': ownerId,
      'display_name': local.displayName.trim().isEmpty
          ? 'Learner'
          : local.displayName.trim(),
      'education_level': _nullIfEmpty(local.educationLevel),
      'grade_or_semester': _nullIfEmpty(local.gradeOrSemester),
      'preferred_language': local.preferredLanguage,
      'learning_goals': _nullIfEmpty(local.learningGoals),
      'explanation_style': _nullIfEmpty(local.explanationStyle),
      'updated_at': now,
    });
    await client.from('learning_preferences').upsert({
      'user_id': ownerId,
      'subjects': local.subjects,
      'learning_goals': _nullIfEmpty(local.learningGoals),
      'explanation_style': _nullIfEmpty(local.explanationStyle),
      'updated_at': now,
    });
    final preset = await ProfileRepository(db).getActiveProfile();
    final prefs =
        await (db.select(db.userProfiles)
              ..orderBy([(t) => OrderingTerm.asc(t.id)])
              ..limit(1))
            .getSingleOrNull();
    await client
        .from('accessibility_settings')
        .upsert(
          _accessibilityRow(
            ownerId,
            prefs?.themeSettings ?? '{}',
            preset?.name ?? 'general',
            now,
          ),
        );
    return 1;
  }

  Map<String, dynamic> _accessibilityRow(
    String ownerId,
    String themeJson,
    String preset,
    String now,
  ) {
    Map<String, dynamic> data = const {};
    try {
      final decoded = _decodeJson(themeJson);
      if (decoded is Map<String, dynamic>) data = decoded;
    } on Object {
      data = const {};
    }
    double numValue(String key, double fallback) {
      final value = data[key];
      return value is num ? value.toDouble() : fallback;
    }

    return {
      'user_id': ownerId,
      'text_scale': numValue('scale', 1.0).clamp(1.0, 2.0),
      'line_height': numValue('lineHeight', 1.55).clamp(1.3, 2.0),
      'letter_spacing': numValue('spacing', 0.0).clamp(0.0, 2.0),
      'reduced_motion': data['motion'] == true,
      'high_contrast': data['contrast'] == true,
      'reading_ruler': data['ruler'] == true,
      'focus_mode': data['focus'] == true,
      'updated_at': now,
    };
  }

  Future<int> _pullProfile(SupabaseClient client, String ownerId) async {
    final remote = await client
        .from('profiles')
        .select()
        .eq('id', ownerId)
        .maybeSingle();
    if (remote == null) return 0;
    final repo = ProfileRepository(db);
    final local = await repo.getAccountProfile(ownerId);
    final remoteUpdated = DateTime.tryParse(
      remote['updated_at'] as String? ?? '',
    );
    final remoteIsNewer =
        local.updatedAt == null ||
        remoteUpdated == null ||
        !local.updatedAt!.isAfter(remoteUpdated);
    if (!remoteIsNewer) return 0;
    final updated = local.copyWith(
      displayName: remote['display_name'] as String? ?? local.displayName,
      educationLevel:
          remote['education_level'] as String? ?? local.educationLevel,
      gradeOrSemester:
          remote['grade_or_semester'] as String? ?? local.gradeOrSemester,
      preferredLanguage:
          remote['preferred_language'] as String? ?? local.preferredLanguage,
      learningGoals: remote['learning_goals'] as String? ?? local.learningGoals,
      explanationStyle:
          remote['explanation_style'] as String? ?? local.explanationStyle,
    );
    await repo.saveAccountProfile(updated);
    // Pull subjects from learning_preferences when present.
    final prefs = await client
        .from('learning_preferences')
        .select()
        .eq('user_id', ownerId)
        .maybeSingle();
    if (prefs != null && prefs['subjects'] is List) {
      final subjects = [
        for (final item in prefs['subjects'] as List)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
      if (subjects.isNotEmpty) {
        await repo.saveAccountProfile(updated.copyWith(subjects: subjects));
      }
    }
    // Bring in reading/accessibility settings when the remote profile is newer.
    final remotePrefs = await client
        .from('accessibility_settings')
        .select()
        .eq('user_id', ownerId)
        .maybeSingle();
    if (remotePrefs != null) {
      final localRow =
          await (db.select(db.userProfiles)
                ..orderBy([(t) => OrderingTerm.desc(t.id)])
                ..limit(1))
              .getSingleOrNull();
      final current = localRow == null
          ? <String, dynamic>{}
          : _safeDecodeJson(localRow.themeSettings);
      final merged = <String, dynamic>{
        ...current,
        if (remotePrefs['text_scale'] is num)
          'scale': remotePrefs['text_scale'],
        if (remotePrefs['line_height'] is num)
          'lineHeight': remotePrefs['line_height'],
        if (remotePrefs['letter_spacing'] is num)
          'spacing': remotePrefs['letter_spacing'],
        'motion': remotePrefs['reduced_motion'] == true,
        'contrast': remotePrefs['high_contrast'] == true,
        'ruler': remotePrefs['reading_ruler'] == true,
        'focus': remotePrefs['focus_mode'] == true,
      };
      final encoded = jsonEncode(merged);
      if (localRow == null) {
        await db
            .into(db.userProfiles)
            .insert(
              UserProfilesCompanion.insert(
                profileType: 'general',
                themeSettings: Value(encoded),
              ),
            );
      } else {
        await (db.update(db.userProfiles)
              ..where((t) => t.id.equals(localRow.id)))
            .write(UserProfilesCompanion(themeSettings: Value(encoded)));
      }
    }
    return 1;
  }

  Future<int> _pushNotes(SupabaseClient client, String ownerId) async {
    final rows = await db.select(db.notes).get();
    var count = 0;
    for (final row in rows.where((r) => r.ownerId == ownerId)) {
      await client.from('notes').upsert({
        'id': row.noteId,
        'user_id': ownerId,
        'title': row.title,
        'content': row.content,
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      });
      count++;
    }
    return count;
  }

  Future<int> _pullNotes(SupabaseClient client, String ownerId) async {
    final rows = await client
        .from('notes')
        .select()
        .eq('user_id', ownerId)
        .gt('updated_at', _epoch);
    var count = 0;
    for (final row in rows) {
      final id = row['id'] as String?;
      if (id == null) continue;
      final local = await (db.select(
        db.notes,
      )..where((t) => t.noteId.equals(id))).getSingleOrNull();
      final remoteUpdated =
          DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now();
      if (local != null && local.updatedAt.isAfter(remoteUpdated)) continue;
      await db
          .into(db.notes)
          .insertOnConflictUpdate(
            NotesCompanion.insert(
              noteId: id,
              ownerId: Value(ownerId),
              title: Value(row['title'] as String? ?? 'Untitled note'),
              content: row['content'] as String? ?? '',
              source: const Value('cloud'),
              createdAt: Value(
                DateTime.tryParse(row['created_at'] as String? ?? '') ??
                    remoteUpdated,
              ),
              updatedAt: Value(remoteUpdated),
              deletedAt: Value(
                DateTime.tryParse(row['deleted_at'] as String? ?? ''),
              ),
            ),
          );
      count++;
    }
    return count;
  }

  Future<int> _pushStudySets(SupabaseClient client, String ownerId) async {
    final rows = await db.select(db.studySets).get();
    var count = 0;
    for (final row in rows.where((r) => r.ownerId == ownerId)) {
      await client.from('study_sets').upsert({
        'id': row.setId,
        'user_id': ownerId,
        'type': row.type,
        'title': row.title,
        'payload': _safeDecodeJson(row.payloadJson),
        'source': row.source,
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      });
      count++;
    }
    return count;
  }

  Future<int> _pullStudySets(SupabaseClient client, String ownerId) async {
    final rows = await client
        .from('study_sets')
        .select()
        .eq('user_id', ownerId)
        .gt('updated_at', _epoch);
    var count = 0;
    for (final row in rows) {
      final id = row['id'] as String?;
      if (id == null) continue;
      final local = await (db.select(
        db.studySets,
      )..where((t) => t.setId.equals(id))).getSingleOrNull();
      final remoteUpdated =
          DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now();
      if (local != null && local.updatedAt.isAfter(remoteUpdated)) continue;
      await db
          .into(db.studySets)
          .insertOnConflictUpdate(
            StudySetsCompanion.insert(
              setId: id,
              ownerId: Value(ownerId),
              type: row['type'] as String? ?? 'flashcards',
              title: Value(row['title'] as String? ?? 'Study set'),
              payloadJson: Value(_encodePayload(row['payload'])),
              source: Value(row['source'] as String? ?? 'cloud'),
              createdAt: Value(
                DateTime.tryParse(row['created_at'] as String? ?? '') ??
                    remoteUpdated,
              ),
              updatedAt: Value(remoteUpdated),
              deletedAt: Value(
                DateTime.tryParse(row['deleted_at'] as String? ?? ''),
              ),
            ),
          );
      count++;
    }
    return count;
  }

  Future<int> _pushChats(SupabaseClient client, String ownerId) async {
    final sessions = await (db.select(
      db.chatSessions,
    )..where((t) => t.ownerId.equals(ownerId))).get();
    var count = 0;
    for (final session in sessions) {
      await client.from('chat_sessions').upsert({
        'id': session.sessionId,
        'user_id': ownerId,
        'title': session.title,
        'created_at': session.createdAt.toUtc().toIso8601String(),
        'updated_at': session.updatedAt.toUtc().toIso8601String(),
        'deleted_at': session.deletedAt?.toUtc().toIso8601String(),
      });
      final messages = await (db.select(
        db.chatMessages,
      )..where((m) => m.sessionId.equals(session.sessionId))).get();
      for (final message in messages) {
        await client.from('chat_messages').upsert({
          'id': message.messageId,
          'session_id': message.sessionId,
          'user_id': ownerId,
          'role': message.role,
          'content': message.content,
          'created_at': message.createdAt.toUtc().toIso8601String(),
        });
        count++;
      }
      count++;
    }
    return count;
  }

  Future<int> _pullChats(SupabaseClient client, String ownerId) async {
    final sessions = await client
        .from('chat_sessions')
        .select()
        .eq('user_id', ownerId)
        .gt('updated_at', _epoch);
    var count = 0;
    for (final row in sessions) {
      final id = row['id'] as String?;
      if (id == null) continue;
      final local = await (db.select(
        db.chatSessions,
      )..where((t) => t.sessionId.equals(id))).getSingleOrNull();
      final remoteUpdated =
          DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now();
      if (local != null && local.updatedAt.isAfter(remoteUpdated)) continue;
      await db
          .into(db.chatSessions)
          .insertOnConflictUpdate(
            ChatSessionsCompanion.insert(
              sessionId: id,
              ownerId: Value(ownerId),
              title: Value(row['title'] as String? ?? 'New chat'),
              profile: Value(local?.profile ?? 'general'),
              createdAt: Value(
                DateTime.tryParse(row['created_at'] as String? ?? '') ??
                    remoteUpdated,
              ),
              updatedAt: Value(remoteUpdated),
              deletedAt: Value(
                DateTime.tryParse(row['deleted_at'] as String? ?? ''),
              ),
            ),
          );
      count++;
    }
    final deletedIds = [
      for (final row in sessions)
        if (row['deleted_at'] != null && row['id'] is String)
          row['id'] as String,
    ];
    for (final id in deletedIds) {
      final messages = await (db.select(
        db.chatMessages,
      )..where((m) => m.sessionId.equals(id))).get();
      for (final message in messages) {
        final remoteDeleted = await client
            .from('chat_sessions')
            .select('deleted_at')
            .eq('id', id)
            .maybeSingle();
        if (remoteDeleted?['deleted_at'] == null) continue;
        await (db.delete(
          db.chatMessages,
        )..where((m) => m.messageId.equals(message.messageId))).go();
      }
    }
    final messages = await client
        .from('chat_messages')
        .select()
        .eq('user_id', ownerId)
        .gt('created_at', _epoch);
    for (final row in messages) {
      final id = row['id'] as String?;
      final sessionId = row['session_id'] as String?;
      if (id == null || sessionId == null) continue;
      final exists = await (db.select(
        db.chatMessages,
      )..where((m) => m.messageId.equals(id))).getSingleOrNull();
      if (exists != null) continue;
      final session = await (db.select(
        db.chatSessions,
      )..where((t) => t.sessionId.equals(sessionId))).getSingleOrNull();
      if (session == null) continue;
      await db
          .into(db.chatMessages)
          .insert(
            ChatMessagesCompanion.insert(
              messageId: id,
              sessionId: sessionId,
              role: row['role'] as String? ?? 'user',
              content: row['content'] as String? ?? '',
              createdAt: Value(
                DateTime.tryParse(row['created_at'] as String? ?? '') ??
                    DateTime.now(),
              ),
            ),
          );
      count++;
    }
    return count;
  }

  static const String _epoch = '2000-01-01T00:00:00Z';

  static String? _nullIfEmpty(String value) =>
      value.trim().isEmpty ? null : value.trim();

  static dynamic _decodeJson(String raw) => jsonDecode(raw);

  static Map<String, dynamic> _safeDecodeJson(String raw) {
    try {
      final value = jsonDecode(raw);
      if (value is Map<String, dynamic>) return value;
    } on Object {
      // Fall through to empty payload.
    }
    return <String, dynamic>{};
  }

  static String _encodePayload(dynamic payload) {
    if (payload is String) return payload;
    return jsonEncode(payload ?? <String, dynamic>{});
  }
}
