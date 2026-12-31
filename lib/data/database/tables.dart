// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/data/database/tables.dart
//
// Drift table definitions for local, encrypted study data:
//   - learner presentation preferences
//   - per-account profile details (local guest or signed-in account)
//   - chat sessions and messages
//   - notes and saved study sets (flashcards, quizzes, mind maps)
// ============================================================================

import 'package:drift/drift.dart';

/// Learner accessibility preset and settings.
class UserProfiles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get profileType => text()();
  TextColumn get themeSettings => text().withDefault(const Constant('{}'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Profile details for one owner. The owner is the signed-in Supabase user id,
/// or 'local' for guest / offline use. Rows are kept separate so accounts on
/// the same device never read each other's cached profile.
@DataClassName('AccountProfileRecord')
class AccountProfiles extends Table {
  TextColumn get ownerId => text()();
  TextColumn get displayName => text().withDefault(const Constant(''))();
  TextColumn get email => text().withDefault(const Constant(''))();
  TextColumn get educationLevel => text().withDefault(const Constant(''))();
  TextColumn get gradeOrSemester => text().withDefault(const Constant(''))();
  TextColumn get subjectsJson => text().withDefault(const Constant('[]'))();
  TextColumn get learningGoals => text().withDefault(const Constant(''))();
  TextColumn get preferredLanguage =>
      text().withDefault(const Constant('English'))();
  TextColumn get explanationStyle =>
      text().withDefault(const Constant('Balanced'))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {ownerId};
}

/// One saved chat conversation. History is stored on the device automatically.
class ChatSessions extends Table {
  TextColumn get sessionId => text()();
  TextColumn get ownerId => text().withDefault(const Constant('local'))();
  TextColumn get title => text().withDefault(const Constant('New chat'))();
  TextColumn get profile => text().withDefault(const Constant('dyslexia'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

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

/// A saved study note. Content is the learner's own or extracted text.
class Notes extends Table {
  TextColumn get noteId => text()();
  TextColumn get ownerId => text().withDefault(const Constant('local'))();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get content => text()();
  TextColumn get source => text().withDefault(const Constant('typed'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {noteId};
}

/// A saved interactive study set: flashcards, quiz or mind map.
@DataClassName('StudySetRecord')
class StudySets extends Table {
  TextColumn get setId => text()();
  TextColumn get ownerId => text().withDefault(const Constant('local'))();
  TextColumn get type => text()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get payloadJson => text().withDefault(const Constant('{}'))();
  TextColumn get source => text().withDefault(const Constant('assistant'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {setId};
}
