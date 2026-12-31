// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/onboarding/onboarding_screen.dart
//
// First-run introduction. Explains what the app does and what it keeps private.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final features = <(IconData, String, String)>[
      (
        Icons.chat_bubble_outline,
        'A chat that helps you study',
        'Ask in your own words. Your chat history saves by itself on this device.',
      ),
      (
        Icons.picture_as_pdf_outlined,
        'Send your notes as a PDF or photo',
        'Add a PDF file or a photo of your notes. The app reads the text on your phone.',
      ),
      (
        Icons.lightbulb_outline,
        'Clear breakdowns, not just maps',
        'Get the big picture, key ideas, small steps, word help, mind maps, flashcards and a quiz.',
      ),
      (
        Icons.record_voice_over_outlined,
        'Made for easy reading',
        'Big buttons, clear text and read-aloud. Choose the look that feels right for you.',
      ),
      (
        Icons.offline_bolt_outlined,
        'Offline AI is optional',
        'The English offline model is about 397 MB. You can download it in the next step or later in Settings, preferably over Wi-Fi. It then works without internet. The app still works while it downloads.',
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 40,
                  maxWidth: 620,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppTheme.headerGradient(scheme),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.asset(
                              'assets/branding/app_icon_512.png',
                              width: 76,
                              height: 76,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.psychology,
                                size: 48,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'NeuroScript AI',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'A study chat for students with different learning needs.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: Colors.white.withValues(alpha: 0.94),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    for (final (icon, title, desc) in features)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: scheme.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    icon,
                                    size: 22,
                                    color: scheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: theme.textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        desc,
                                        style: theme.textTheme.bodyMedium,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      'The profile choices are optional study preferences, not diagnoses. You can combine any reading and accessibility settings with any profile.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => context.go('/profile_select'),
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Get started'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
