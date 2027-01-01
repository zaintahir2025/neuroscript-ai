// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/providers.dart
//
// Riverpod dependency injection and shared reactive state.
// ============================================================================

import 'dart:convert';

import 'package:drift/drift.dart' show OrderingTerm, Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_config.dart';
import '../core/models/profile_type.dart';
import '../core/models/reply_language.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/database/database.dart' show AppDatabase;
import '../data/repositories/chat_repository.dart';
import '../data/repositories/profile_repository.dart';
import '../data/repositories/study_repository.dart';
import '../services/ai_chat_service.dart';
import '../services/ai_settings_service.dart';
import '../services/auth_service.dart';
import '../services/local_llm.dart';
import '../services/privacy_settings_service.dart';
import '../services/sync_service.dart';

final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.watch(appDatabaseProvider));
});

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(ref.watch(appDatabaseProvider));
});

final studyRepositoryProvider = Provider<StudyRepository>((ref) {
  return StudyRepository(ref.watch(appDatabaseProvider));
});

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

/// Current Supabase auth state (null stream when Supabase is not initialized).
final authStateProvider = StreamProvider<AuthState?>((ref) {
  if (!AuthService.isAvailable) return Stream<AuthState?>.value(null);
  return Supabase.instance.client.auth.onAuthStateChange.map<AuthState?>(
    (state) => state,
  );
});

final currentUserIdProvider = Provider<String?>((ref) {
  ref.watch(authStateProvider);
  if (!AuthService.isAvailable) return null;
  return Supabase.instance.client.auth.currentUser?.id;
});

/// Local data owner: the signed-in user id, or 'local' for guest use.
final dataOwnerProvider = Provider<String>((ref) {
  return ref.watch(currentUserIdProvider) ?? 'local';
});

final privacySettingsServiceProvider = Provider<PrivacySettingsService>((ref) {
  return PrivacySettingsService(vault: const FlutterSecretVault());
});

/// True only when the learner chose to sync chat history to their account.
final chatSyncEnabledProvider = FutureProvider<bool>((ref) async {
  return ref.watch(privacySettingsServiceProvider).chatSyncEnabled();
});

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(
    db: ref.watch(appDatabaseProvider),
    vault: const FlutterSecretVault(),
    privacy: ref.watch(privacySettingsServiceProvider),
  );
});

/// Runs a quiet background sync after changes, on sign-in and on app resume.
/// It is debounced and never overlaps another sync job.
class AutoSync {
  AutoSync(this._ref);

  final Ref _ref;
  DateTime _lastRequest = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> trigger({bool force = false}) async {
    final owner = _ref.read(dataOwnerProvider);
    if (owner == 'local') return;
    final now = DateTime.now();
    if (!force && now.difference(_lastRequest) < const Duration(seconds: 5)) {
      return;
    }
    _lastRequest = now;
    try {
      await _ref.read(syncServiceProvider).syncAll(owner);
      _ref.invalidate(accountProfileProvider);
      _ref.invalidate(notesProvider);
      _ref.invalidate(studySetsProvider);
      _ref.invalidate(chatSessionsProvider);
    } on Object {
      // Automatic sync failures stay quiet. Profile shows manual sync status.
    }
  }
}

final autoSyncProvider = Provider<AutoSync>((ref) => AutoSync(ref));

final aiSettingsServiceProvider = Provider<AiSettingsService>((ref) {
  return AiSettingsService(vault: const FlutterSecretVault());
});

/// User-controlled cloud consent, offline-only choice and personal key.
final aiSettingsProvider = FutureProvider<CloudAiSettings>((ref) async {
  return ref.watch(aiSettingsServiceProvider).load();
});

/// One shared on-device model manager for onboarding, Settings and chat.
final localModelManagerProvider = Provider<LocalModelManager>((ref) {
  final manager = LocalModelManager();
  ref.onDispose(manager.dispose);
  return manager;
});

/// Session access token for the Supabase Edge Function (null for guests).
final edgeAccessTokenProvider = Provider<String?>((ref) {
  ref.watch(authStateProvider);
  if (!AuthService.isAvailable) return null;
  return Supabase.instance.client.auth.currentSession?.accessToken;
});

/// True when a cloud request could be sent right now (configured + consent).
final cloudAiReadyProvider = Provider<bool>((ref) {
  final config = ref.watch(appConfigProvider);
  final settings = ref.watch(aiSettingsProvider).value;
  if (settings == null || !settings.cloudAllowed) return false;
  final hasEdge =
      config.edgeEnabled && ref.watch(edgeAccessTokenProvider) != null;
  final hasKey = settings.hasApiKey && config.allowCloudAi;
  return hasEdge || hasKey;
});

final aiChatServiceProvider = FutureProvider<AiChatService>((ref) async {
  final config = ref.watch(appConfigProvider);
  final token = ref.watch(edgeAccessTokenProvider);
  final settings = await ref.watch(aiSettingsProvider.future);
  final manager = ref.watch(localModelManagerProvider);
  if (!ref.mounted) throw StateError('Request cancelled');
  final service = AiChatService(
    config: config,
    settings: settings,
    edgeAccessToken: token,
    localLlm: LocalLlm(manager: manager),
  );
  ref.onDispose(service.close);
  return service;
});

final activeProfileProvider = FutureProvider<ProfileType?>((ref) async {
  final repo = ref.watch(profileRepositoryProvider);
  return repo.getActiveProfile();
}, retry: (_, _) => null);

final chatSessionsProvider = FutureProvider<List<ChatSessionSummary>>((
  ref,
) async {
  final owner = ref.watch(dataOwnerProvider);
  return ref.watch(chatRepositoryProvider).listSessions(ownerId: owner);
});

final accountProfileProvider = FutureProvider<AccountProfile>((ref) async {
  final owner = ref.watch(dataOwnerProvider);
  return ref.watch(profileRepositoryProvider).getAccountProfile(owner);
});

final notesProvider = FutureProvider<List<Note>>((ref) async {
  final owner = ref.watch(dataOwnerProvider);
  return ref.watch(studyRepositoryProvider).listNotes(owner);
});

final studySetsProvider = FutureProvider<List<StudySet>>((ref) async {
  final owner = ref.watch(dataOwnerProvider);
  return ref.watch(studyRepositoryProvider).listStudySets(owner);
});

final noteProvider = FutureProvider.autoDispose.family<Note?, String>((
  ref,
  noteId,
) async {
  final owner = ref.watch(dataOwnerProvider);
  return ref.watch(studyRepositoryProvider).getNote(noteId, owner);
});

final studySetProvider = FutureProvider.autoDispose.family<StudySet?, String>((
  ref,
  setId,
) async {
  final owner = ref.watch(dataOwnerProvider);
  return ref.watch(studyRepositoryProvider).getStudySet(setId, owner);
});

final chatMessagesProvider = FutureProvider.autoDispose
    .family<List<ChatMessage>, String>((ref, sessionId) async {
      return ref.watch(chatRepositoryProvider).getMessages(sessionId);
    });

/// Accessibility and reply preferences. Saved in the profile theme settings.
/// These preferences are independent of the selected profile preset.
class AccessibilityPreferences {
  const AccessibilityPreferences({
    this.textScale = 1.0,
    this.lineHeight = 1.55,
    this.letterSpacing = 0.0,
    this.reducedMotion = false,
    this.highContrast = false,
    this.readingRuler = false,
    this.focusMode = false,
    this.replyLanguage = ReplyLanguage.english,
  });

  final double textScale;
  final double lineHeight;
  final double letterSpacing;
  final bool reducedMotion;
  final bool highContrast;
  final bool readingRuler;
  final bool focusMode;
  final ReplyLanguage replyLanguage;

  AccessibilityPreferences copyWith({
    double? textScale,
    double? lineHeight,
    double? letterSpacing,
    bool? reducedMotion,
    bool? highContrast,
    bool? readingRuler,
    bool? focusMode,
    ReplyLanguage? replyLanguage,
  }) {
    return AccessibilityPreferences(
      textScale: textScale ?? this.textScale,
      lineHeight: lineHeight ?? this.lineHeight,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      highContrast: highContrast ?? this.highContrast,
      readingRuler: readingRuler ?? this.readingRuler,
      focusMode: focusMode ?? this.focusMode,
      replyLanguage: replyLanguage ?? this.replyLanguage,
    );
  }

  Map<String, Object> toJson() => {
    'scale': textScale,
    'lineHeight': lineHeight,
    'spacing': letterSpacing,
    'motion': reducedMotion,
    'contrast': highContrast,
    'ruler': readingRuler,
    'focus': focusMode,
    'language': replyLanguage.code,
  };

  static AccessibilityPreferences fromJson(Map<String, dynamic> values) {
    double number(String key, double fallback) {
      final value = values[key];
      return value is num ? value.toDouble() : fallback;
    }

    return AccessibilityPreferences(
      textScale: number('scale', 1.0).clamp(1.0, 2.0),
      lineHeight: number('lineHeight', 1.55).clamp(1.3, 2.0),
      letterSpacing: number('spacing', 0.0).clamp(0.0, 2.0),
      reducedMotion: values['motion'] == true,
      highContrast: values['contrast'] == true,
      readingRuler: values['ruler'] == true,
      focusMode: values['focus'] == true,
      replyLanguage: ReplyLanguage.fromCode(values['language'] as String?),
    );
  }
}

class AccessibilityPreferencesNotifier
    extends Notifier<AccessibilityPreferences> {
  @override
  AccessibilityPreferences build() {
    final db = ref.read(appDatabaseProvider);
    var changed = false;
    listenSelf((previous, _) {
      if (previous != null) changed = true;
    });
    ref.onDispose(() => changed = true);
    Future<void> restore() async {
      try {
        final profile =
            await (db.select(db.userProfiles)
                  ..orderBy([(p) => OrderingTerm.desc(p.id)])
                  ..limit(1))
                .getSingleOrNull();
        if (changed || profile == null || !ref.mounted) return;
        final values = jsonDecode(profile.themeSettings);
        if (values is Map) {
          state = AccessibilityPreferences.fromJson(
            Map<String, dynamic>.from(values),
          );
        }
      } on Object {
        // Keep defaults when old settings cannot be read.
      }
    }

    restore();
    return const AccessibilityPreferences();
  }

  /// Reloads saved preferences after a cloud sync.
  Future<void> reloadFromStorage() async {
    final db = ref.read(appDatabaseProvider);
    try {
      final profile =
          await (db.select(db.userProfiles)
                ..orderBy([(p) => OrderingTerm.desc(p.id)])
                ..limit(1))
              .getSingleOrNull();
      if (profile == null || !ref.mounted) return;
      final values = jsonDecode(profile.themeSettings);
      if (values is Map) {
        state = AccessibilityPreferences.fromJson(
          Map<String, dynamic>.from(values),
        );
      }
    } on Object {
      // Keep current values when saved settings cannot be read.
    }
  }

  Future<void> persist() async {
    final db = ref.read(appDatabaseProvider);
    final json = jsonEncode(state.toJson());
    await db.customUpdate(
      'UPDATE user_profiles SET theme_settings = ? WHERE id = (SELECT MAX(id) FROM user_profiles)',
      variables: [Variable.withString(json)],
    );
  }

  void setTextScale(double scale) => state = state.copyWith(textScale: scale);
  void setLineHeight(double value) => state = state.copyWith(lineHeight: value);
  void setLetterSpacing(double value) =>
      state = state.copyWith(letterSpacing: value);
  void setReducedMotion(bool val) => state = state.copyWith(reducedMotion: val);
  void setHighContrast(bool val) => state = state.copyWith(highContrast: val);
  void setReadingRuler(bool val) => state = state.copyWith(readingRuler: val);
  void setFocusMode(bool val) => state = state.copyWith(focusMode: val);
  void setReplyLanguage(ReplyLanguage language) =>
      state = state.copyWith(replyLanguage: language);
}

final accessibilityPreferencesProvider =
    NotifierProvider<
      AccessibilityPreferencesNotifier,
      AccessibilityPreferences
    >(AccessibilityPreferencesNotifier.new);
