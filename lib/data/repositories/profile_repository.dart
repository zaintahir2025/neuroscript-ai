// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/data/repositories/profile_repository.dart
//
// Stores the chosen learner presentation preset in the encrypted database.
// ============================================================================

import 'package:drift/drift.dart';

import '../../core/models/profile_type.dart';
import '../database/database.dart';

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
}
