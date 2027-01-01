// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/data/repositories/chat_repository.dart
//
// Chat history storage. All data stays on the device in the encrypted database.
// Sessions belong to an owner (signed-in user id or 'local' guest) so separate
// accounts on the same device do not see each other's chats.
// ============================================================================

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/database.dart';

/// A file the student attached to a chat message.
class ChatAttachment {
  const ChatAttachment({
    required this.name,
    required this.kind,
    required this.text,
  });

  /// File name shown in the chat.
  final String name;

  /// 'pdf' or 'image'.
  final String kind;

  /// Text extracted from the file on the device.
  final String text;

  Map<String, dynamic> toJson() => {'name': name, 'kind': kind, 'text': text};

  factory ChatAttachment.fromJson(Map<String, dynamic> json) => ChatAttachment(
    name: json['name'] as String? ?? 'file',
    kind: json['kind'] as String? ?? 'file',
    text: json['text'] as String? ?? '',
  );
}

/// One saved message in a chat session.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.sessionId,
    required this.role,
    required this.content,
    required this.attachments,
    required this.answerSource,
    required this.createdAt,
  });

  final String id;
  final String sessionId;

  /// 'user' or 'assistant'.
  final String role;
  final String content;
  final List<ChatAttachment> attachments;

  /// 'offline', 'local', 'edge', 'gemini' or 'none' ('proxy' is legacy).
  final String answerSource;
  final DateTime createdAt;

  bool get fromUser => role == 'user';
}

/// Summary of a saved chat shown in the history list.
class ChatSessionSummary {
  const ChatSessionSummary({
    required this.id,
    required this.title,
    required this.preview,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String preview;
  final DateTime updatedAt;
}

class ChatRepository {
  ChatRepository(this.db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase db;
  final Uuid _uuid;

  /// Creates an empty chat. The title is set from the first message.
  Future<String> createSession({
    required String profile,
    String ownerId = 'local',
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await db
        .into(db.chatSessions)
        .insert(
          ChatSessionsCompanion.insert(
            sessionId: id,
            ownerId: Value(ownerId),
            profile: Value(profile),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return id;
  }

  Future<List<ChatSessionSummary>> listSessions({
    String ownerId = 'local',
  }) async {
    final sessions =
        await (db.select(db.chatSessions)
              ..where((t) => t.ownerId.equals(ownerId) & t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
            .get();
    final result = <ChatSessionSummary>[];
    for (final session in sessions) {
      final messages =
          await (db.select(db.chatMessages)
                ..where((m) => m.sessionId.equals(session.sessionId))
                ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]))
              .get();
      final preview = messages.isEmpty
          ? 'No messages yet'
          : (messages.last.content.trim().replaceAll(RegExp(r'\s+'), ' '));
      result.add(
        ChatSessionSummary(
          id: session.sessionId,
          title: session.title,
          preview: preview.length > 90
              ? '${preview.substring(0, 90)}…'
              : preview,
          updatedAt: session.updatedAt,
        ),
      );
    }
    return result;
  }

  Future<String?> getSessionTitle(String sessionId) async {
    final row =
        await (db.select(db.chatSessions)..where(
              (t) => t.sessionId.equals(sessionId) & t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    return row?.title;
  }

  Future<List<ChatMessage>> getMessages(String sessionId) async {
    final session =
        await (db.select(db.chatSessions)..where(
              (t) => t.sessionId.equals(sessionId) & t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (session == null) return const [];
    final rows =
        await (db.select(db.chatMessages)
              ..where((m) => m.sessionId.equals(sessionId))
              ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]))
            .get();
    return [
      for (final row in rows)
        ChatMessage(
          id: row.messageId,
          sessionId: row.sessionId,
          role: row.role,
          content: row.content,
          attachments: _decodeAttachments(row.attachmentsJson),
          answerSource: row.answerSource,
          createdAt: row.createdAt,
        ),
    ];
  }

  /// Saves a message and moves the chat to the top of the history list.
  Future<ChatMessage> addMessage({
    required String sessionId,
    required String role,
    required String content,
    List<ChatAttachment> attachments = const [],
    String answerSource = 'none',
  }) async {
    final now = DateTime.now();
    final id = _uuid.v4();
    await db
        .into(db.chatMessages)
        .insert(
          ChatMessagesCompanion.insert(
            messageId: id,
            sessionId: sessionId,
            role: role,
            content: content,
            attachmentsJson: Value(
              jsonEncode([for (final a in attachments) a.toJson()]),
            ),
            answerSource: Value(answerSource),
            createdAt: Value(now),
          ),
        );
    // First user message becomes the chat title.
    if (role == 'user') {
      final session = await (db.select(
        db.chatSessions,
      )..where((t) => t.sessionId.equals(sessionId))).getSingleOrNull();
      if (session != null &&
          (session.title == 'New chat' || session.title.isEmpty)) {
        final clean = content.trim().replaceAll(RegExp(r'\s+'), ' ');
        final title = clean.isEmpty
            ? (attachments.isEmpty ? 'New chat' : attachments.first.name)
            : (clean.length > 48 ? '${clean.substring(0, 48)}…' : clean);
        await (db.update(
          db.chatSessions,
        )..where((t) => t.sessionId.equals(sessionId))).write(
          ChatSessionsCompanion(title: Value(title), updatedAt: Value(now)),
        );
      } else {
        await (db.update(db.chatSessions)
              ..where((t) => t.sessionId.equals(sessionId)))
            .write(ChatSessionsCompanion(updatedAt: Value(now)));
      }
    }
    return ChatMessage(
      id: id,
      sessionId: sessionId,
      role: role,
      content: content,
      attachments: attachments,
      answerSource: answerSource,
      createdAt: now,
    );
  }

  Future<void> renameSession(String sessionId, String title) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    await (db.update(
      db.chatSessions,
    )..where((t) => t.sessionId.equals(sessionId))).write(
      ChatSessionsCompanion(
        title: Value(clean),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Soft-deletes a session so the deletion can also be synced to the cloud.
  /// The fresh updatedAt lets incremental sync pick up the tombstone.
  Future<void> deleteSession(String sessionId) async {
    final now = DateTime.now();
    await (db.update(
      db.chatSessions,
    )..where((t) => t.sessionId.equals(sessionId))).write(
      ChatSessionsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  List<ChatAttachment> _decodeAttachments(String raw) {
    try {
      final data = jsonDecode(raw);
      if (data is! List) return const [];
      return [
        for (final item in data)
          if (item is Map<String, dynamic>) ChatAttachment.fromJson(item),
      ];
    } on FormatException {
      return const [];
    }
  }
}
