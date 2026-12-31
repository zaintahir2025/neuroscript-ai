// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/core/routing/app_router.dart
//
// GoRouter routes and onboarding guard. Primary destinations are Home, AI Chat,
// Study Library and Profile. Settings and auth are reachable from Profile.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/login_screen.dart';
import '../../features/chat/chat_list_screen.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/library/library_screen.dart';
import '../../features/library/note_editor_screen.dart';
import '../../features/library/study_set_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/onboarding/profile_select_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/providers.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/splash/splash_screen.dart';

/// Pure route guard. First-time users go to onboarding. Users with a saved
/// profile skip onboarding and land on Home.
String? evaluateAppRouteGuard({
  required bool isLoading,
  required dynamic profile,
  required String matchedLocation,
}) {
  if (isLoading) return null;
  if (matchedLocation == '/splash') return null;
  final isOnboarding =
      matchedLocation == '/onboarding' || matchedLocation == '/profile_select';
  if (profile == null) {
    return isOnboarding ? null : '/onboarding';
  }
  if (isOnboarding) return '/home';
  return null;
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final activeProfileAsync = ref.watch(activeProfileProvider);
  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) => evaluateAppRouteGuard(
      isLoading: activeProfileAsync.isLoading,
      profile: activeProfileAsync.value,
      matchedLocation: state.matchedLocation,
    ),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(
        path: '/profile_select',
        builder: (_, _) => const ProfileSelectScreen(),
      ),
      GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/chats', builder: (_, _) => const ChatListScreen()),
      GoRoute(
        path: '/chat/:id',
        builder: (_, state) => ChatScreen(
          sessionId: state.pathParameters['id']!,
          initialPrompt: state.extra is String ? state.extra as String : null,
        ),
      ),
      GoRoute(path: '/library', builder: (_, _) => const LibraryScreen()),
      GoRoute(
        path: '/library/new_note',
        builder: (_, _) => const NoteEditorScreen(),
      ),
      GoRoute(
        path: '/library/note/:id',
        builder: (_, state) =>
            NoteEditorScreen(noteId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/library/set/:id',
        builder: (_, state) =>
            StudySetScreen(setId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(
        path: '/profile/edit',
        builder: (_, _) => const EditProfileScreen(),
      ),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Not found')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('This screen was not found.'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => context.go('/home'),
                child: const Text('Go to Home'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
});
