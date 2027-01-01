// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: test/chat_repository_test.dart
//
// Checks local chat history: auto save, title from first message, ordering,
// attachments, rename and cascade delete.
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/data/database/database.dart';
import 'package:neuro_script/data/repositories/chat_repository.dart';

void main() {
  late AppDatabase db;
  late ChatRepository repo;

  setUp(() {
    db = AppDatabase.memory();
    repo = ChatRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('creates a chat and saves messages in order', () async {
    final id = await repo.createSession(profile: 'dyslexia');
    await repo.addMessage(sessionId: id, role: 'user', content: 'Hello there');
    await repo.addMessage(
      sessionId: id,
      role: 'assistant',
      content: 'Hi! Send your notes.',
      answerSource: 'offline',
    );
    final messages = await repo.getMessages(id);
    expect(messages.length, 2);
    expect(messages.first.fromUser, isTrue);
    expect(messages.last.fromUser, isFalse);
    expect(messages.last.answerSource, 'offline');
  });

  test('first user message sets the chat title', () async {
    final id = await repo.createSession(profile: 'adhd');
    await repo.addMessage(
      sessionId: id,
      role: 'user',
      content: 'Please break down photosynthesis for my exam',
    );
    final sessions = await repo.listSessions();
    expect(
      sessions.single.title,
      'Please break down photosynthesis for my exam',
    );
    expect(sessions.single.preview, contains('photosynthesis'));
  });

  test('long first message title is shortened', () async {
    final id = await repo.createSession(profile: 'autism');
    await repo.addMessage(sessionId: id, role: 'user', content: 'a' * 80);
    expect((await repo.getSessionTitle(id))!.length, 49);
  });

  test('attachments are saved and read back', () async {
    final id = await repo.createSession(profile: 'dyslexia');
    await repo.addMessage(
      sessionId: id,
      role: 'user',
      content: 'See attached',
      attachments: const [
        ChatAttachment(
          name: 'notes.pdf',
          kind: 'pdf',
          text: 'Mitochondria make energy.',
        ),
      ],
    );
    final message = (await repo.getMessages(id)).single;
    expect(message.attachments.single.name, 'notes.pdf');
    expect(message.attachments.single.kind, 'pdf');
    expect(message.attachments.single.text, contains('Mitochondria'));
  });

  test('rename and delete session work and delete removes messages', () async {
    final id = await repo.createSession(profile: 'dyslexia');
    await repo.addMessage(sessionId: id, role: 'user', content: 'Hi');
    await repo.renameSession(id, 'Biology revision');
    expect(await repo.getSessionTitle(id), 'Biology revision');
    await repo.deleteSession(id);
    expect(await repo.listSessions(), isEmpty);
    expect(await repo.getMessages(id), isEmpty);
  });

  test('rename and delete bump updatedAt so changes sync', () async {
    final id = await repo.createSession(profile: 'dyslexia');
    final created = await (db.select(
      db.chatSessions,
    )..where((t) => t.sessionId.equals(id))).getSingle();
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await repo.renameSession(id, 'Renamed chat');
    final renamed = await (db.select(
      db.chatSessions,
    )..where((t) => t.sessionId.equals(id))).getSingle();
    expect(renamed.updatedAt.isAfter(created.updatedAt), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await repo.deleteSession(id);
    final deleted = await (db.select(
      db.chatSessions,
    )..where((t) => t.sessionId.equals(id))).getSingle();
    expect(deleted.deletedAt, isNotNull);
    expect(deleted.updatedAt.isBefore(deleted.deletedAt!), isFalse);
  });

  test('sessions are listed newest updated first', () async {
    final first = await repo.createSession(profile: 'dyslexia');
    final second = await repo.createSession(profile: 'dyslexia');
    await repo.addMessage(
      sessionId: first,
      role: 'user',
      content: 'Older chat',
    );
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await repo.addMessage(
      sessionId: second,
      role: 'user',
      content: 'Newer chat',
    );
    final sessions = await repo.listSessions();
    expect(sessions.first.id, second);
  });
}
