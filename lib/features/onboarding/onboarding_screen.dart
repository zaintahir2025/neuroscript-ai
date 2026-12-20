// ============================================================================
// NeuroScript AI: Learning Assistant for Students with Dyslexia, ADHD, and Autism
// File: lib/features/onboarding/onboarding_screen.dart
//
// Description:
//   First-run introduction screen for the mobile learning assistant.
//   Explains current features: selectable presentation settings, local database
//   encryption at rest, and source-linked cards in the bundled study units.
//
// Key Concepts:
//   - Responsive Viewport Constraints: Uses scroll and width constraints to
//     accommodate varying phone sizes and text scaling.
//   - Clear Value Proposition: Sets expectations about privacy, offline support,
//     and profile personalization prior to learner profiling.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_button.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 48,
                    maxWidth: 640,
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 24,
                          ),
                          decoration: BoxDecoration(
                            gradient: AppTheme.headerGradient(colorScheme),
                            borderRadius: BorderRadius.circular(26),
                            boxShadow: [
                              BoxShadow(
                                color: colorScheme.primary.withValues(
                                  alpha: 0.25,
                                ),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 88,
                                height: 88,
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.12,
                                      ),
                                      blurRadius: 14,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(19),
                                  child: Image.asset(
                                    'assets/branding/app_icon_512.png',
                                    width: 76,
                                    height: 76,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) => Icon(
                                      Icons.psychology,
                                      size: 44,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'NeuroScript AI',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'A learning assistant for students with dyslexia, ADHD, or autism.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.92),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        _featureRow(
                          icon: Icons.verified_user_outlined,
                          title: 'Source-Linked Active Recall',
                          desc: 'Study cards and concept maps can show the source lines stored with each item.',
                          colorScheme: colorScheme,
                          theme: theme,
                        ),
                        const SizedBox(height: 16),
                        _featureRow(
                          icon: Icons.account_tree_outlined,
                          title: 'Interactive Concept Maps',
                          desc: 'Explore structural visual relationships between terms with pinch-to-zoom.',
                          colorScheme: colorScheme,
                          theme: theme,
                        ),
                        const SizedBox(height: 16),
                        _featureRow(
                          icon: Icons.lock_outline,
                          title: 'Local and Offline First',
                          desc: 'Your photos stay on this device. Notes are saved locally. Online lessons ask before sharing text with the server and Google Gemini.',
                          colorScheme: colorScheme,
                          theme: theme,
                        ),
                        const Spacer(),
                        const SizedBox(height: 24),
                        AppButton(
                          label: 'Get Started',
                          icon: Icons.arrow_forward,
                          onPressed: () => context.go('/profile_select'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _featureRow({
    required IconData icon,
    required String title,
    required String desc,
    required ColorScheme colorScheme,
    required ThemeData theme,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: colorScheme.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(desc, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
