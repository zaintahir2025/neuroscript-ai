// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/common/study_nav.dart
//
// Bottom navigation: Chats and Settings. Hidden when text is very large so
// study content keeps the space.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class StudyNavBar extends StatelessWidget {
  const StudyNavBar({super.key, required this.index});

  /// 0 = Chats, 1 = Settings.
  final int index;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(1) >= 1.5) {
      return const SizedBox.shrink();
    }
    final router = GoRouter.maybeOf(context);
    return NavigationBar(
      selectedIndex: index,
      onDestinationSelected: (i) {
        if (i == index) return;
        if (i == 0) {
          router?.go('/chats');
        } else {
          router?.go('/settings');
        }
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.chat_bubble_outline),
          selectedIcon: Icon(Icons.chat_bubble_rounded),
          label: 'Chats',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings_rounded),
          label: 'Settings',
        ),
      ],
    );
  }
}
