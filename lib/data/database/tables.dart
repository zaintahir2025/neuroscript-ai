// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/data/database/tables.dart
//
// Drift table definitions for local, encrypted chat history.
// ============================================================================

import 'package:drift/drift.dart';

/// Learner accessibility preset and settings. No account is required yet.
class UserProfiles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get profileType => text()();
  TextColumn get themeSettings => text().withDefault(const Constant('{}'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// One saved chat conversation. History is stored on the device automatically.
class ChatSessions extends Table {
  TextColumn get sessionId => text()();
  TextColumn get title => text().withDefault(const Constant('New chat'))();
  TextColumn get profile => text().withDefault(const Constant('dyslexia'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {sessionId};
}

/// One chat message. Attachments store file name, type and extracted text.
class ChatMessages extends Table {
  TextColumn get messageId => text()();
  TextColumn get sessionId => text().references(
    ChatSessions,
    #sessionId,
    onDelete: KeyAction.cascade,
  )();
  TextColumn get role => text()();
  TextColumn get content => text()();
  TextColumn get attachmentsJson => text().withDefault(const Constant('[]'))();
  TextColumn get answerSource => text().withDefault(const Constant('none'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {messageId};
}
