// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/sync_service.dart
//
// Offline-first synchronization with Supabase. Local Drift/SQLite remains the
// source of truth. When the learner is signed in, sync pushes and pulls
// profile details, accessibility settings, notes, study sets, and (only after
// explicit opt-in) chat sessions and messages.
//
// - One sync runs at a time; a second request for the same owner joins it.
// - Sync is incremental: only rows changed since the last successful sync are
//   pushed or pulled. Pulls use paginated ranges in fixed pages.
// - Transient failures retry with bounded exponential backoff.
// - Conflicts use last-write-wins by updated_at (deletions are tombstones with
//   a fresh updated_at), and every query is scoped by the signed-in user id.
// - Personal API keys and the on-device model file are never synced.
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/database/database.dart';
import '../data/repositories/profile_repository.dart';
import 'ai_settings_service.dart' show FlutterSecretVault, SecretVault;
import 'privacy_settings_service.dart';

class SyncResult {
  const SyncResult({
    this.pushed = 0,
    this.pulled = 0,
    this.failed = 0,
    this.message = '',
    this.chatsSkipped = false,
  });

  final int pushed;
  final int pulled;
  final int failed;
  final String message;

  /// True when chat history was not synced because the learner has not opted in.
  final bool chatsSkipped;

  bool get ok => failed == 0;
}

/// Small data-access seam over Supabase so sync logic can be tested without a
/// live backend. Every query is scoped by owner and time.
abstract interface class SyncBackend {
  String? get signedInUserId;

  Future<void> upsert(String table, Map<String, dynamic> row);

  Future<List<Map<String, dynamic>>> selectRange({
    required String table,
    required String ownerColumn,
    required String ownerId,
    required DateTime? since,
    required String timeColumn,
    required int from,
    required int to,
  });
}

class SupabaseSyncBackend implements SyncBackend {
  SupabaseSyncBackend(this._client);

  final SupabaseClient _client;

  @override
  String? get signedInUserId => _client.auth.currentUser?.id;

  @override
  Future<void> upsert(String table, Map<String, dynamic> row) async {
    await _client.from(table).upsert(row);
  }

  @override
  Future<List<Map<String, dynamic>>> selectRange({
    required String table,
    required String ownerColumn,
    required String ownerId,
    required DateTime? since,
    required String timeColumn,
    required int from,
    required int to,
  }) {
    var query = _client.from(table).select().eq(ownerColumn, ownerId);
    if (since != null) {
      query = query.gte(timeColumn, since.toUtc().toIso8601String());
    }
    return query.order(timeColumn, ascending: true).range(from, to);
  }
}

class SyncService {
  SyncService({
    required this.db,
    SupabaseClient? client,
    SyncBackend? backend,
    SecretVault? vault,
    PrivacySettingsService? privacy,
    Future<void> Function(Duration)? delay,
  }) : _injectedClient = client,
       _injectedBackend = backend,
       _vault = vault ?? const FlutterSecretVault(),
       _privacy = privacy ?? PrivacySettingsService(vault: vault),
       _delay = delay ?? Future<void>.delayed;

  final AppDatabase db;
  final SupabaseClient? _injectedClient;
  final SyncBackend? _injectedBackend;
  final SecretVault _vault;
  final PrivacySettingsService _privacy;
  final Future<void> Function(Duration) _delay;

  static const int _pageSize = 500;
  static const int _maxRetries = 3;
  static const int _maxPullRows = 50000;
  static const String _lastSyncPrefix = 'neuroscript_sync_last_';
  static const String _chatsSyncPrefix = 'neuroscript_sync_chats_';

  Future<SyncResult>? _running;
  String? _runningOwner;

  SupabaseClient? get _client {
    if (_injectedClient != null) return _injectedClient;
    try {
      return Supabase.instance.client;
    } on Object {
      return null;
    }
  }

  SyncBackend? get _backend {
    final injected = _injectedBackend;
    if (injected != null) return injected;
    final client = _client;
    return client == null ? null : SupabaseSyncBackend(client);
  }

  bool get isAvailable => _backend != null;

  String _lastSyncKey(String ownerId) => '$_lastSyncPrefix$ownerId';

  /// Time of the last fully successful sync for [ownerId], or null.
  Future<DateTime?> lastSuccessfulSync(String ownerId) async {
    try {
      final raw = await _vault.read(_lastSyncKey(ownerId));
      if (raw == null) return null;
      return DateTime.tryParse(raw);
    } on Object {
      return null;
    }
  }

  /// Pushes and pulls all supported data for [ownerId]. Only call when signed
  /// in with a valid user id (not 'local').
  Future<SyncResult> syncAll(String ownerId) async {
    final running = _running;
    if (running != null) {
      if (_runningOwner == ownerId) return running;
      return const SyncResult(failed: 1, message: 'A sync is already running.');
    }
    final future = Future<SyncResult>.sync(() => _syncAll(ownerId));
    _running = future;
    _runningOwner = ownerId;
    try {
      return await future;
    } finally {
      if (identical(_running, future)) {
        _running = null;
        _runningOwner = null;
      }
    }
  }

  Future<SyncResult> _syncAll(String ownerId) async {
    final backend = _backend;
    if (backend == null || ownerId == 'local') {
      return const SyncResult(
        failed: 1,
        message: 'Sign in first to sync your learning data.',
      );
    }
    if (backend.signedInUserId != ownerId) {
      return const SyncResult(
        failed: 1,
        message: 'Your session changed. Sign in again.',
      );
    }

    // Rows changed during this sync have updated_at after startedAt, so the
    // next sync (>= startedAt) picks them up. Relative server time is not used
    // because device clocks can differ.
    final startedAt = DateTime.now().toUtc();
    final lastSync = await lastSuccessfulSync(ownerId);
    final since = lastSync;
    final syncChats = await _privacy.chatSyncEnabled();
    final chatsMarker = await _readVault('$_chatsSyncPrefix$ownerId');
    final chatSince = chatsMarker == null ? null : since;

    var pushed = 0;
    var pulled = 0;
    var failed = 0;
    var chatFailed = false;

    Future<void> pull(Future<int> Function() action) async {
      try {
        pulled += await _withRetry(action);
      } on Object {
        failed++;
      }
    }

    Future<void> push(Future<int> Function() action) async {
      try {
        pushed += await _withRetry(action);
      } on Object {
        failed++;
      }
    }

    // Pull first so a new device receives remote data before local rows are
    // pushed. Each pull step keeps a newer local row, so conflicts are not
    // silently overwritten.
    await pull(() => _pullProfile(backend, ownerId, since));
    await push(() => _pushProfile(backend, ownerId, since));
    await pull(() => _pullNotes(backend, ownerId, since));
    await push(() => _pushNotes(backend, ownerId, since));
    await pull(() => _pullStudySets(backend, ownerId, since));
    await push(() => _pushStudySets(backend, ownerId, since));
    if (syncChats) {
      final before = failed;
      await pull(() => _pullChats(backend, ownerId, chatSince));
      await push(() => _pushChats(backend, ownerId, chatSince));
      chatFailed = failed > before;
      if (!chatFailed) {
        try {
          await _vault.write(
            '$_chatsSyncPrefix$ownerId',
            startedAt.toIso8601String(),
          );
        } on Object {
          // The chat sync itself succeeded even if the marker failed.
        }
      }
    }

    if (failed == 0) {
      try {
        await _vault.write(_lastSyncKey(ownerId), startedAt.toIso8601String());
      } on Object {
        // The sync itself succeeded even if the marker could not be stored.
      }
    }

    return SyncResult(
      pushed: pushed,
      pulled: pulled,
      failed: failed,
      chatsSkipped: !syncChats,
      message: failed == 0
          ? 'Sync finished. $pushed sent, $pulled received.'
          : 'Sync finished with $failed step(s) failed. Check your network and try again.',
    );
  }

  /// Bounded retry with exponential backoff for temporary network or server
  /// failures. Permanent errors (for example a rejected row) fail at once.
  Future<int> _withRetry(Future<int> Function() action) async {
    var attempt = 0;
    while (true) {
      try {
        return await action();
      } on Object catch (error) {
        if (attempt >= _maxRetries - 1 || !_isTransient(error)) rethrow;
        await _delay(Duration(milliseconds: 400 * (1 << attempt)));
        attempt++;
      }
    }
  }

  static bool _isTransient(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is HttpException ||
        error is http.ClientException) {
      return true;
    }
    if (error is PostgrestException) {
      final code = int.tryParse(error.code ?? '');
      return code == null ||
          code == 408 ||
          code == 429 ||
          (code >= 500 && code < 600);
    }
    return false;
  }

  Future<String?> _readVault(String key) async {
    try {
      return await _vault.read(key);
    } on Object {
      return null;
    }
  }

  bool _changedSince(DateTime? updatedAt, DateTime? since) =>
      since == null || updatedAt == null || updatedAt.isAfter(since);

  Future<List<Map<String, dynamic>>> _pullTable(
    SyncBackend backend, {
    required String table,
    required String ownerColumn,
    required String ownerId,
    required DateTime? since,
    String timeColumn = 'updated_at',
  }) async {
    final out = <Map<String, dynamic>>[];
    var offset = 0;
    while (out.length < _maxPullRows) {
      final page = await backend.selectRange(
        table: table,
        ownerColumn: ownerColumn,
        ownerId: ownerId,
        since: since,
        timeColumn: timeColumn,
        from: offset,
        to: offset + _pageSize - 1,
      );
      out.addAll(page);
      if (page.length < _pageSize) break;
      offset += _pageSize;
    }
    return out;
  }

  Future<int> _pushProfile(
    SyncBackend backend,
    String ownerId,
    DateTime? since,
  ) async {
    final repo = ProfileRepository(db);
    final local = await repo.getAccountProfile(ownerId);
    final changedAt = local.updatedAt;
    // Only push a profile that exists locally and changed since the last sync.
    if (changedAt == null) return 0;
    if (since != null && !changedAt.isAfter(since)) return 0;
    // Reuse the local change time so the next incremental pull does not
    // re-fetch rows this device just pushed.
    final now = changedAt.toUtc().toIso8601String();
    await backend.upsert('profiles', {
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
    await backend.upsert('learning_preferences', {
      'user_id': ownerId,
      'subjects': local.subjects,
      'learning_goals': _nullIfEmpty(local.learningGoals),
      'explanation_style': _nullIfEmpty(local.explanationStyle),
      'updated_at': now,
    });
    final preset = await repo.getActiveProfile();
    final prefs = await (db.select(
      db.userProfiles,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    await backend.upsert(
      'accessibility_settings',
      _accessibilityRow(
        ownerId,
        prefs.isEmpty ? '{}' : prefs.first.themeSettings,
        preset?.name ?? 'general',
        now,
      ),
    );
    return 3;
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

  Future<int> _pullProfile(
    SyncBackend backend,
    String ownerId,
    DateTime? since,
  ) async {
    var count = 0;
    final profileRows = await _pullTable(
      backend,
      table: 'profiles',
      ownerColumn: 'id',
      ownerId: ownerId,
      since: since,
    );
    final repo = ProfileRepository(db);
    for (final remote in profileRows) {
      final local = await repo.getAccountProfile(ownerId);
      final remoteUpdated = DateTime.tryParse(
        remote['updated_at'] as String? ?? '',
      );
      final remoteIsNewer =
          local.updatedAt == null ||
          remoteUpdated == null ||
          !local.updatedAt!.isAfter(remoteUpdated);
      if (!remoteIsNewer) continue;
      final updated = local.copyWith(
        displayName: remote['display_name'] as String? ?? local.displayName,
        educationLevel:
            remote['education_level'] as String? ?? local.educationLevel,
        gradeOrSemester:
            remote['grade_or_semester'] as String? ?? local.gradeOrSemester,
        preferredLanguage:
            remote['preferred_language'] as String? ?? local.preferredLanguage,
        learningGoals:
            remote['learning_goals'] as String? ?? local.learningGoals,
        explanationStyle:
            remote['explanation_style'] as String? ?? local.explanationStyle,
      );
      await repo.saveAccountProfile(updated);
      count++;
    }

    final prefRows = await _pullTable(
      backend,
      table: 'learning_preferences',
      ownerColumn: 'user_id',
      ownerId: ownerId,
      since: since,
    );
    for (final prefs in prefRows) {
      if (prefs['subjects'] is! List) continue;
      final subjects = [
        for (final item in prefs['subjects'] as List)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
      final current = await repo.getAccountProfile(ownerId);
      if (_sameSubjects(current.subjects, subjects)) continue;
      await repo.saveAccountProfile(current.copyWith(subjects: subjects));
      count++;
    }

    final accessibilityRows = await _pullTable(
      backend,
      table: 'accessibility_settings',
      ownerColumn: 'user_id',
      ownerId: ownerId,
      since: since,
    );
    for (final remotePrefs in accessibilityRows) {
      final localRows = await (db.select(
        db.userProfiles,
      )..orderBy([(t) => OrderingTerm.desc(t.id)])).get();
      final current = localRows.isEmpty
          ? <String, dynamic>{}
          : _safeDecodeJson(localRows.first.themeSettings);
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
      if (localRows.isEmpty) {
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
              ..where((t) => t.id.equals(localRows.first.id)))
            .write(UserProfilesCompanion(themeSettings: Value(encoded)));
      }
      count++;
    }
    return count;
  }

  static bool _sameSubjects(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<int> _pushNotes(
    SyncBackend backend,
    String ownerId,
    DateTime? since,
  ) async {
    final rows = await db.select(db.notes).get();
    var count = 0;
    for (final row in rows) {
      if (row.ownerId != ownerId) continue;
      if (!_changedSince(row.updatedAt, since)) continue;
      await backend.upsert('notes', {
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

  Future<int> _pullNotes(
    SyncBackend backend,
    String ownerId,
    DateTime? since,
  ) async {
    final rows = await _pullTable(
      backend,
      table: 'notes',
      ownerColumn: 'user_id',
      ownerId: ownerId,
      since: since,
    );
    var count = 0;
    for (final row in rows) {
      final id = row['id'] as String?;
      if (id == null) continue;
      final local = await (db.select(
        db.notes,
      )..where((t) => t.noteId.equals(id))).getSingleOrNull();
      final remoteUpdated =
          DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc();
      if (local != null && local.updatedAt.isAfter(remoteUpdated)) continue;
      final remoteDeleted = DateTime.tryParse(
        row['deleted_at'] as String? ?? '',
      );
      if (local != null &&
          local.deletedAt?.toUtc() == remoteDeleted?.toUtc() &&
          !local.updatedAt.isBefore(remoteUpdated)) {
        continue;
      }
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
              deletedAt: Value(remoteDeleted),
            ),
          );
      count++;
    }
    return count;
  }

  Future<int> _pushStudySets(
    SyncBackend backend,
    String ownerId,
    DateTime? since,
  ) async {
    final rows = await db.select(db.studySets).get();
    var count = 0;
    for (final row in rows) {
      if (row.ownerId != ownerId) continue;
      if (!_changedSince(row.updatedAt, since)) continue;
      await backend.upsert('study_sets', {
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

  Future<int> _pullStudySets(
    SyncBackend backend,
    String ownerId,
    DateTime? since,
  ) async {
    final rows = await _pullTable(
      backend,
      table: 'study_sets',
      ownerColumn: 'user_id',
      ownerId: ownerId,
      since: since,
    );
    var count = 0;
    for (final row in rows) {
      final id = row['id'] as String?;
      if (id == null) continue;
      final local = await (db.select(
        db.studySets,
      )..where((t) => t.setId.equals(id))).getSingleOrNull();
      final remoteUpdated =
          DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc();
      if (local != null && local.updatedAt.isAfter(remoteUpdated)) continue;
      final remoteDeleted = DateTime.tryParse(
        row['deleted_at'] as String? ?? '',
      );
      if (local != null &&
          local.deletedAt?.toUtc() == remoteDeleted?.toUtc() &&
          !local.updatedAt.isBefore(remoteUpdated)) {
        continue;
      }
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
              deletedAt: Value(remoteDeleted),
            ),
          );
      count++;
    }
    return count;
  }

  Future<int> _pushChats(
    SyncBackend backend,
    String ownerId,
    DateTime? since,
  ) async {
    final sessions = await (db.select(
      db.chatSessions,
    )..where((t) => t.ownerId.equals(ownerId))).get();
    var count = 0;
    for (final session in sessions) {
      if (!_changedSince(session.updatedAt, since)) continue;
      await backend.upsert('chat_sessions', {
        'id': session.sessionId,
        'user_id': ownerId,
        'title': session.title,
        'created_at': session.createdAt.toUtc().toIso8601String(),
        'updated_at': session.updatedAt.toUtc().toIso8601String(),
        'deleted_at': session.deletedAt?.toUtc().toIso8601String(),
      });
      count++;
      final messages = await (db.select(
        db.chatMessages,
      )..where((m) => m.sessionId.equals(session.sessionId))).get();
      for (final message in messages) {
        await backend.upsert('chat_messages', {
          'id': message.messageId,
          'session_id': message.sessionId,
          'user_id': ownerId,
          'role': message.role,
          'content': message.content,
          'created_at': message.createdAt.toUtc().toIso8601String(),
        });
        count++;
      }
    }
    return count;
  }

  Future<int> _pullChats(
    SyncBackend backend,
    String ownerId,
    DateTime? since,
  ) async {
    final sessions = await _pullTable(
      backend,
      table: 'chat_sessions',
      ownerColumn: 'user_id',
      ownerId: ownerId,
      since: since,
    );
    var count = 0;
    for (final row in sessions) {
      final id = row['id'] as String?;
      if (id == null) continue;
      final local = await (db.select(
        db.chatSessions,
      )..where((t) => t.sessionId.equals(id))).getSingleOrNull();
      final remoteUpdated =
          DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc();
      final remoteDeleted = DateTime.tryParse(
        row['deleted_at'] as String? ?? '',
      );
      // A remote tombstone deletes the local messages for that session.
      if (remoteDeleted != null && (local == null || local.deletedAt == null)) {
        await (db.delete(
          db.chatMessages,
        )..where((m) => m.sessionId.equals(id))).go();
        count++;
      }
      if (local != null && local.updatedAt.isAfter(remoteUpdated)) continue;
      if (local != null &&
          local.deletedAt?.toUtc() == remoteDeleted?.toUtc() &&
          !local.updatedAt.isBefore(remoteUpdated)) {
        continue;
      }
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
              deletedAt: Value(remoteDeleted),
            ),
          );
      count++;
    }
    if (sessions.isEmpty) return count;

    final messages = await _pullTable(
      backend,
      table: 'chat_messages',
      ownerColumn: 'user_id',
      ownerId: ownerId,
      since: since,
      timeColumn: 'created_at',
    );
    for (final row in messages) {
      final id = row['id'] as String?;
      final sessionId = row['session_id'] as String?;
      if (id == null || sessionId == null) continue;
      final session = await (db.select(
        db.chatSessions,
      )..where((t) => t.sessionId.equals(sessionId))).getSingleOrNull();
      if (session == null || session.deletedAt != null) continue;
      final exists = await (db.select(
        db.chatMessages,
      )..where((m) => m.messageId.equals(id))).getSingleOrNull();
      if (exists != null) continue;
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
                    DateTime.now().toUtc(),
              ),
            ),
          );
      count++;
    }
    return count;
  }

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
