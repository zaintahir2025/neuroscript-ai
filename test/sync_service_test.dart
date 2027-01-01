// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: test/sync_service_test.dart
//
// Regression tests for SyncService: correct pushed/pulled counters, opt-in
// chat history sync, incremental sync, tombstone handling, single-flight and
// retry behaviour. Uses an in-memory backend; no network calls are made.
// ============================================================================

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/data/database/database.dart';
import 'package:neuro_script/data/repositories/chat_repository.dart';
import 'package:neuro_script/data/repositories/profile_repository.dart';
import 'package:neuro_script/data/repositories/study_repository.dart';
import 'package:neuro_script/services/ai_settings_service.dart';
import 'package:neuro_script/services/privacy_settings_service.dart';
import 'package:neuro_script/services/sync_service.dart';

class _MemoryVault implements SecretVault {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _FakeBackend implements SyncBackend {
  _FakeBackend(this.signedInUserId);

  @override
  final String? signedInUserId;
  final Map<String, List<Map<String, dynamic>>> tables = {};
  final List<String> upserted = [];
  final Set<String> failingTables = {};
  int selectCalls = 0;
  int transientFailuresLeft = 0;

  static String _key(Map<String, dynamic> row) =>
      (row['id'] ?? row['user_id'] ?? row['user_id']) as String;

  List<Map<String, dynamic>> _table(String name) =>
      tables.putIfAbsent(name, () => []);

  @override
  Future<void> upsert(String table, Map<String, dynamic> row) async {
    if (failingTables.contains(table)) {
      throw const SocketException('offline');
    }
    if (transientFailuresLeft > 0) {
      transientFailuresLeft--;
      throw const SocketException('offline');
    }
    final rows = _table(table);
    final index = rows.indexWhere((r) => _key(r) == _key(row));
    if (index >= 0) {
      rows[index] = Map<String, dynamic>.from(row);
    } else {
      rows.add(Map<String, dynamic>.from(row));
    }
    upserted.add(table);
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
  }) async {
    if (failingTables.contains(table)) {
      throw const SocketException('offline');
    }
    selectCalls++;
    final rows =
        _table(table).where((r) => r[ownerColumn] == ownerId).where((r) {
          if (since == null) return true;
          final raw = r[timeColumn];
          if (raw is! String) return true;
          final at = DateTime.tryParse(raw);
          return at == null || !at.isBefore(since);
        }).toList()..sort(
          (a, b) => (a[timeColumn] as String? ?? '').compareTo(
            b[timeColumn] as String? ?? '',
          ),
        );
    if (from >= rows.length) return const [];
    final end = (to + 1) > rows.length ? rows.length : to + 1;
    return rows.sublist(from, end);
  }
}

void main() {
  const owner = '11111111-1111-1111-1111-111111111111';
  late AppDatabase db;
  late _MemoryVault vault;
  late _FakeBackend backend;
  late PrivacySettingsService privacy;
  late SyncService service;

  setUp(() {
    db = AppDatabase.memory();
    vault = _MemoryVault();
    backend = _FakeBackend(owner);
    privacy = PrivacySettingsService(vault: vault);
    service = SyncService(
      db: db,
      backend: backend,
      vault: vault,
      privacy: privacy,
      delay: (_) async {},
    );
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'counters separate pushed and pulled rows and keep chat off by default',
    () async {
      final study = StudyRepository(db);
      final chat = ChatRepository(db);
      await ProfileRepository(db).saveAccountProfile(
        const AccountProfile(ownerId: owner, displayName: 'Ayesha'),
      );
      await study.saveNote(ownerId: owner, title: 'Cells', content: 'Cells');
      final session = await chat.createSession(
        profile: 'general',
        ownerId: owner,
      );
      await chat.addMessage(sessionId: session, role: 'user', content: 'Hello');

      final result = await service.syncAll(owner);

      expect(result.ok, isTrue);
      expect(result.chatsSkipped, isTrue);
      expect(result.pulled, 0);
      // 3 profile rows + 1 note.
      expect(result.pushed, 4);
      expect(backend.tables['chat_sessions'] ?? const [], isEmpty);
      expect(backend.tables['chat_messages'] ?? const [], isEmpty);

      await privacy.setChatSyncEnabled(true);
      final withChats = await service.syncAll(owner);
      expect(withChats.chatsSkipped, isFalse);
      // Chat session and its one message are now pushed.
      expect(withChats.pushed, 2);
      expect((backend.tables['chat_sessions'] ?? const []).length, 1);
      expect((backend.tables['chat_messages'] ?? const []).length, 1);
    },
  );

  test('second sync with no changes sends and receives nothing', () async {
    final study = StudyRepository(db);
    await study.saveNote(ownerId: owner, title: 'Cells', content: 'Cells');
    final first = await service.syncAll(owner);
    expect(first.pushed, 1);
    final second = await service.syncAll(owner);
    expect(second.pushed, 0);
    expect(second.pulled, 0);
    expect(second.failed, 0);
  });

  test('remote rows and tombstones are pulled into local storage', () async {
    final study = StudyRepository(db);
    final id = await study.saveNote(
      ownerId: owner,
      title: 'Cells',
      content: 'Cells',
    );
    await service.syncAll(owner);

    final now = DateTime.now().toUtc().add(const Duration(seconds: 5));
    backend.tables['notes']!.add({
      'id': 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
      'user_id': owner,
      'title': 'Remote note',
      'content': 'From another device',
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
      'deleted_at': null,
    });
    final deleted = backend.tables['notes']!.firstWhere((r) => r['id'] == id);
    deleted['deleted_at'] = now.toIso8601String();
    deleted['updated_at'] = now.toIso8601String();

    final result = await service.syncAll(owner);
    expect(result.pulled, 2);
    final notes = await study.listNotes(owner);
    expect(notes.map((n) => n.title), ['Remote note']);
  });

  test('a transient failure retries and still succeeds', () async {
    final study = StudyRepository(db);
    await study.saveNote(ownerId: owner, title: 'Cells', content: 'Cells');
    backend.transientFailuresLeft = 2;
    final result = await service.syncAll(owner);
    expect(result.ok, isTrue);
    expect(result.failed, 0);
    expect(await service.lastSuccessfulSync(owner), isNotNull);
  });

  test('a failed step is counted and last sync time is not advanced', () async {
    final study = StudyRepository(db);
    await study.saveNote(ownerId: owner, title: 'Cells', content: 'Cells');
    backend.failingTables.add('notes');
    final result = await service.syncAll(owner);
    expect(result.ok, isFalse);
    expect(result.failed, greaterThan(0));
    expect(await service.lastSuccessfulSync(owner), isNull);
    expect((await study.listNotes(owner)).length, 1);
  });

  test('a second request for the same owner joins the running sync', () async {
    final study = StudyRepository(db);
    await study.saveNote(ownerId: owner, title: 'Cells', content: 'Cells');
    final first = service.syncAll(owner);
    final second = service.syncAll(owner);
    final results = await Future.wait([first, second]);
    expect(identical(results[0], results[1]), isTrue);
  });

  test('chat history sync is off until the learner opts in', () async {
    final service = PrivacySettingsService(vault: vault);
    expect(await service.chatSyncEnabled(), isFalse);
    await service.setChatSyncEnabled(true);
    expect(await service.chatSyncEnabled(), isTrue);
    await service.setChatSyncEnabled(false);
    expect(await service.chatSyncEnabled(), isFalse);
  });

  test('a session for another user is rejected', () async {
    final other = SyncService(
      db: db,
      backend: _FakeBackend('someone-else'),
      vault: vault,
    );
    final result = await other.syncAll(owner);
    expect(result.ok, isFalse);
    expect(result.message, contains('session'));
  });
}
