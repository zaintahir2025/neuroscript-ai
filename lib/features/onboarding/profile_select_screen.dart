// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/onboarding/profile_select_screen.dart
//
// Lets the student pick how the app should look and how answers should be
// written. The choice can be changed in Settings. It is not a diagnosis.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_palettes.dart';
import '../../data/repositories/profile_repository.dart';
import '../providers.dart';
import '../settings/offline_ai_card.dart';

class ProfileSelectScreen extends ConsumerStatefulWidget {
  const ProfileSelectScreen({super.key});

  @override
  ConsumerState<ProfileSelectScreen> createState() =>
      _ProfileSelectScreenState();
}

class _ProfileSelectScreenState extends ConsumerState<ProfileSelectScreen> {
  ProfileType _selected = ProfileType.general;
  bool _saving = false;
  final _name = TextEditingController();
  final _subjects = TextEditingController();
  final _goals = TextEditingController();
  String _level = 'General learner';
  static const _levels = [
    'Primary school',
    'Secondary school',
    'College',
    'University',
    'Vocational',
    'General learner',
  ];

  @override
  void dispose() {
    _name.dispose();
    _subjects.dispose();
    _goals.dispose();
    super.dispose();
  }

  IconData _icon(ProfileType type) => switch (type) {
    ProfileType.general => Icons.school_outlined,
    ProfileType.adhd => Icons.timer_outlined,
    ProfileType.dyslexia => Icons.auto_stories_outlined,
    ProfileType.autism => Icons.spa_outlined,
  };

  List<Color> _swatches(ProfileType type) => switch (type) {
    ProfileType.general => const [
      AppPalettes.generalPrimary,
      AppPalettes.generalSecondary,
      AppPalettes.generalBackground,
    ],
    ProfileType.adhd => const [
      AppPalettes.adhdPrimary,
      AppPalettes.adhdSecondary,
      AppPalettes.adhdBackground,
    ],
    ProfileType.dyslexia => const [
      AppPalettes.dyslexiaPrimary,
      AppPalettes.dyslexiaSecondary,
      AppPalettes.dyslexiaBackground,
    ],
    ProfileType.autism => const [
      AppPalettes.autismPrimary,
      AppPalettes.autismSecondary,
      AppPalettes.autismBackground,
    ],
  };

  Future<void> _continue() async {
    setState(() => _saving = true);
    try {
      final profiles = ref.read(profileRepositoryProvider);
      await profiles.saveProfile(_selected);
      final subjects = _subjects.text
          .split(RegExp(r'[,،\n]'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .take(12)
          .toList();
      await profiles.saveAccountProfile(
        AccountProfile(
          ownerId: 'local',
          displayName: _name.text.trim(),
          educationLevel: _level,
          subjects: subjects,
          learningGoals: _goals.text.trim(),
        ),
      );
      ref.invalidate(activeProfileProvider);
      ref.invalidate(accountProfileProvider);
      if (mounted) context.go('/home');
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save your choice. Check storage and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget card(ProfileType p, {required bool large}) {
      final isSelected = p == _selected;
      return Card(
        color: isSelected
            ? Color.lerp(scheme.surface, scheme.primary, 0.06)
            : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isSelected
                ? scheme.primary
                : scheme.outline.withValues(alpha: 0.5),
            width: isSelected ? 2.2 : 1.0,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _selected = p),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: scheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.displayName,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Icon(_icon(p), size: 20, color: scheme.primary),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(p.description, style: theme.textTheme.bodyMedium),
                      if (large) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (final color in _swatches(p))
                              Container(
                                width: 18,
                                height: 18,
                                margin: const EdgeInsets.only(right: 5),
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: scheme.outline.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Choose your style')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Pick the style that feels right for you.',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'This changes colors, text spacing and how the helper writes answers. It is not a diagnosis. You can change it any time in Settings.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final p in ProfileType.values)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: card(p, large: true),
                          ),
                        const SizedBox(height: 8),
                        Text(
                          'Prepare offline AI (optional)',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Download the English model now over Wi-Fi, or skip and add it later in Settings. Nothing large downloads unless you tap the button.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const OfflineAiCard(),
                        const SizedBox(height: 16),
                        Text(
                          'About you (optional)',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'You can skip these and add them later in Profile.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _name,
                          maxLength: 60,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Display name (optional)',
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _level,
                          decoration: const InputDecoration(
                            labelText: 'Education level (optional)',
                          ),
                          items: [
                            for (final level in _levels)
                              DropdownMenuItem(
                                value: level,
                                child: Text(level),
                              ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _level = value);
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _subjects,
                          decoration: const InputDecoration(
                            labelText: 'Subjects of interest (optional)',
                            hintText: 'Example: Biology, Maths',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _goals,
                          maxLength: 200,
                          decoration: const InputDecoration(
                            labelText: 'Learning goals (optional)',
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _saving ? null : _continue,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check),
                    label: const Text('Save and continue'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
