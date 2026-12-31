// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/data/repositories/profile_repository.dart
//
// Stores the chosen learner presentation preset and per-account profile
// details in the encrypted database.
// ============================================================================

import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/models/profile_type.dart';
import '../database/database.dart';

class AccountProfile {
  const AccountProfile({
    required this.ownerId,
    this.displayName = '',
    this.email = '',
    this.educationLevel = '',
    this.gradeOrSemester = '',
    this.subjects = const [],
    this.learningGoals = '',
    this.preferredLanguage = 'English',
    this.explanationStyle = 'Balanced',
    this.updatedAt,
  });

  final String ownerId;
  final String displayName;
  final String email;
  final String educationLevel;
  final String gradeOrSemester;
  final List<String> subjects;
  final String learningGoals;
  final String preferredLanguage;
  final String explanationStyle;
  final DateTime? updatedAt;

  AccountProfile copyWith({
    String? displayName,
    String? email,
    String? educationLevel,
    String? gradeOrSemester,
    List<String>? subjects,
    String? learningGoals,
    String? preferredLanguage,
    String? explanationStyle,
  }) => AccountProfile(
    ownerId: ownerId,
    displayName: displayName ?? this.displayName,
    email: email ?? this.email,
    educationLevel: educationLevel ?? this.educationLevel,
    gradeOrSemester: gradeOrSemester ?? this.gradeOrSemester,
    subjects: subjects ?? this.subjects,
    learningGoals: learningGoals ?? this.learningGoals,
    preferredLanguage: preferredLanguage ?? this.preferredLanguage,
    explanationStyle: explanationStyle ?? this.explanationStyle,
    updatedAt: updatedAt,
  );
}

class ProfileRepository {
  const ProfileRepository(this.db);
  final AppDatabase db;

  Future<ProfileType?> getActiveProfile() async {
    final record =
        await (db.select(db.userProfiles)
              ..orderBy([(t) => OrderingTerm.desc(t.id)])
              ..limit(1))
            .getSingleOrNull();
    if (record == null) return null;
    return ProfileType.fromString(record.profileType);
  }

  Future<void> saveProfile(ProfileType profile) async {
    final existing =
        await (db.select(db.userProfiles)
              ..orderBy([(p) => OrderingTerm.desc(p.id)])
              ..limit(1))
            .getSingleOrNull();
    await db
        .into(db.userProfiles)
        .insert(
          UserProfilesCompanion.insert(
            profileType: profile.name,
            themeSettings: Value(existing?.themeSettings ?? '{}'),
          ),
        );
  }

  Future<void> resetProfile() async {
    await db.delete(db.userProfiles).go();
  }

  Future<AccountProfile> getAccountProfile(String ownerId) async {
    final row = await (db.select(
      db.accountProfiles,
    )..where((t) => t.ownerId.equals(ownerId))).getSingleOrNull();
    if (row == null) return AccountProfile(ownerId: ownerId);
    List<String> subjects = const [];
    try {
      final decoded = jsonDecode(row.subjectsJson);
      if (decoded is List) {
        subjects = [
          for (final item in decoded)
            if (item is String && item.trim().isNotEmpty) item.trim(),
        ];
      }
    } on Object {
      subjects = const [];
    }
    return AccountProfile(
      ownerId: row.ownerId,
      displayName: row.displayName,
      email: row.email,
      educationLevel: row.educationLevel,
      gradeOrSemester: row.gradeOrSemester,
      subjects: subjects,
      learningGoals: row.learningGoals,
      preferredLanguage: row.preferredLanguage,
      explanationStyle: row.explanationStyle,
      updatedAt: row.updatedAt,
    );
  }

  Future<void> saveAccountProfile(AccountProfile profile) async {
    final now = DateTime.now();
    await db
        .into(db.accountProfiles)
        .insertOnConflictUpdate(
          AccountProfilesCompanion.insert(
            ownerId: profile.ownerId,
            displayName: Value(profile.displayName.trim()),
            email: Value(profile.email.trim()),
            educationLevel: Value(profile.educationLevel.trim()),
            gradeOrSemester: Value(profile.gradeOrSemester.trim()),
            subjectsJson: Value(jsonEncode(profile.subjects)),
            learningGoals: Value(profile.learningGoals.trim()),
            preferredLanguage: Value(profile.preferredLanguage.trim()),
            explanationStyle: Value(profile.explanationStyle.trim()),
            updatedAt: Value(now),
          ),
        );
  }
}
