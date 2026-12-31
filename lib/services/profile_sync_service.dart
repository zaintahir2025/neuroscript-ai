import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileSyncService {
  ProfileSyncService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<void> upsertProfile({
    required String userId,
    required String displayName,
    String? educationLevel,
    String? preferredLanguage,
  }) async {
    await _client.from('profiles').upsert({
      'id': userId,
      'display_name': displayName,
      'education_level': educationLevel,
      'preferred_language': preferredLanguage ?? 'English',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<Map<String, dynamic>?> fetchProfile(String userId) async {
    final data = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    return data;
  }
}
