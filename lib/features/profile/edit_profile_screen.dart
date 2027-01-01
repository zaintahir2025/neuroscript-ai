// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/profile/edit_profile_screen.dart
//
// Edits optional student profile details. Updates are saved locally first and
// pushed to the signed-in account when possible. Accessible settings and
// progress are never reset by this screen.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/reply_language.dart';
import '../providers.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  static const _levels = [
    'Primary school',
    'Secondary school',
    'College',
    'University',
    'Vocational',
    'General learner',
  ];
  static const _styles = [
    'Balanced',
    'Short and simple',
    'Very short steps',
    'Detailed explanations',
    'Literal and clear',
  ];

  final _name = TextEditingController();
  final _grade = TextEditingController();
  final _subjects = TextEditingController();
  final _goals = TextEditingController();
  String _level = _levels.last;
  String _style = _styles.first;
  String _language = 'English';
  bool _loaded = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _grade.dispose();
    _subjects.dispose();
    _goals.dispose();
    super.dispose();
  }

  void _fill() {
    if (_loaded) return;
    final profile = ref.read(accountProfileProvider).asData?.value;
    if (profile == null) return;
    _name.text = profile.displayName;
    _grade.text = profile.gradeOrSemester;
    _subjects.text = profile.subjects.join(', ');
    _goals.text = profile.learningGoals;
    if (_levels.contains(profile.educationLevel)) {
      _level = profile.educationLevel;
    }
    if (_styles.contains(profile.explanationStyle)) {
      _style = profile.explanationStyle;
    }
    if (['English', 'Urdu', 'Roman Urdu'].contains(profile.preferredLanguage)) {
      _language = profile.preferredLanguage;
    }
    _loaded = true;
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_name.text.trim().length > 60) {
      setState(() => _error = 'Use 60 characters or fewer for your name.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final owner = ref.read(dataOwnerProvider);
      final current = await ref
          .read(profileRepositoryProvider)
          .getAccountProfile(owner);
      final subjects = _subjects.text
          .split(RegExp(r'[,،\n]'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .take(12)
          .toList();
      await ref
          .read(profileRepositoryProvider)
          .saveAccountProfile(
            current.copyWith(
              displayName: _name.text.trim(),
              educationLevel: _level,
              gradeOrSemester: _grade.text.trim(),
              subjects: subjects,
              learningGoals: _goals.text.trim(),
              preferredLanguage: _language,
              explanationStyle: _style,
            ),
          );
      // Keep the reply language preference in step with the profile language.
      final replyLanguage = switch (_language) {
        'Urdu' => ReplyLanguage.urdu,
        'Roman Urdu' => ReplyLanguage.romanUrdu,
        _ => ReplyLanguage.english,
      };
      final notifier = ref.read(accessibilityPreferencesProvider.notifier);
      notifier.setReplyLanguage(replyLanguage);
      await notifier.persist();
      ref.invalidate(accountProfileProvider);
      // Push changes to the signed-in account when possible (best effort).
      if (owner != 'local') {
        await ref.read(autoSyncProvider).trigger(force: true);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile saved.')));
      context.pop();
    } on Object {
      if (mounted) {
        setState(() => _error = 'Could not save your profile. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final async = ref.watch(accountProfileProvider);
    _fill();

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Could not load your profile. Try again.'),
                ),
              ),
              data: (_) => ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                children: [
                  Text(
                    'All fields are optional. Use what helps you learn.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _name,
                    maxLength: 60,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _level,
                    decoration: const InputDecoration(
                      labelText: 'Education level',
                    ),
                    items: [
                      for (final level in _levels)
                        DropdownMenuItem(value: level, child: Text(level)),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _level = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _grade,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Class, grade or semester (optional)',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _subjects,
                    decoration: const InputDecoration(
                      labelText: 'Subjects of interest (optional)',
                      hintText: 'Example: Biology, Maths, English',
                      helperText: 'Separate subjects with commas.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _goals,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 300,
                    decoration: const InputDecoration(
                      labelText: 'Learning goals (optional)',
                      hintText: 'Example: Prepare for my biology test',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _style,
                    decoration: const InputDecoration(
                      labelText: 'Preferred explanation style',
                    ),
                    items: [
                      for (final style in _styles)
                        DropdownMenuItem(value: style, child: Text(style)),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _style = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _language,
                    decoration: const InputDecoration(
                      labelText: 'Preferred reply language',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'English',
                        child: Text('English'),
                      ),
                      DropdownMenuItem(
                        value: 'Roman Urdu',
                        child: Text('Roman Urdu'),
                      ),
                      DropdownMenuItem(value: 'Urdu', child: Text('Urdu')),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _language = value);
                    },
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: TextStyle(color: scheme.error)),
                  ],
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: const Text('Save profile'),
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
