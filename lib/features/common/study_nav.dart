// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/common/study_nav.dart
//
// Primary bottom navigation: Home, Chat, Library, Profile. It stays visible
// at every text size so essential navigation never disappears. Navigation
// labels use a clamped text scale so they fit; page content still scales.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class StudyNavBar extends StatelessWidget {
  const StudyNavBar({super.key, required this.index});

  /// 0 = Home, 1 = AI Chat, 2 = Study Library, 3 = Profile.
  final int index;

  static const _routes = ['/home', '/chats', '/library', '/profile'];

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: NavigationBar(
        selectedIndex: index.clamp(0, 3),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (i) {
          if (i == index) return;
          final router = GoRouter.maybeOf(context);
          router?.go(_routes[i]);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Chat',
          ),
          NavigationDestination(
            icon: Icon(Icons.collections_bookmark_outlined),
            selectedIcon: Icon(Icons.collections_bookmark),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
