// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/settings/settings_screen.dart
//
// Profile preset, reading comfort settings, privacy details and data reset.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_config.dart';
import '../../core/models/profile_type.dart';
import '../../core/models/reply_language.dart';
import '../../core/widgets/section_header.dart';
import '../common/study_nav.dart';
import '../providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  Future<void> _confirmDeleteAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Delete all local data?'),
        content: const Text(
          'This deletes every saved chat and your preferences on this device. You cannot undo this.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep my data'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(appDatabaseProvider).clearAllData();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not clear all data. Please try again.'),
          ),
        );
      }
      return;
    }
    ref.invalidate(appDatabaseProvider);
    ref.invalidate(accessibilityPreferencesProvider);
    ref.invalidate(activeProfileProvider);
    ref.invalidate(chatSessionsProvider);
    if (mounted) context.go('/splash');
  }

  void _showPrivacy() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Privacy'),
        content: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Chat history and preferences are stored only on this device '
              'in an encrypted local database.',
            ),
            SizedBox(height: 10),
            Text(
              'Photos and PDFs are read on this device. Raw photo files are '
              'not stored in the chat. Only the text you attach is saved with '
              'the message.',
            ),
            SizedBox(height: 10),
            Text(
              'When you send a message, its text and attached text go to the '
              'configured AI service (Gemini directly, or your own server). '
              'Do not send private details.',
            ),
            SizedBox(height: 10),
            Text('Account sign-in and cloud sync are not available yet.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAbout() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('About NeuroScript AI'),
        content: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Version $kAppVersion',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            Text(
              'An inclusive study chat for students with different learning needs at school, college, university and other learning settings. '
              'It helps students break down their notes for daily learning and exam preparation.',
            ),
            SizedBox(height: 10),
            Text(
              'The profile presets are study preferences, not diagnoses. '
              'The app does not diagnose or treat any condition. Learning benefit '
              'has not been measured yet.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final profile =
        ref.watch(activeProfileProvider).value ?? ProfileType.general;
    final a11y = ref.watch(accessibilityPreferencesProvider);
    final notifier = ref.read(accessibilityPreferencesProvider.notifier);
    final config = ref.watch(appConfigProvider);
    final aiLabel = config.directGemini
        ? 'Gemini (direct from this phone). If Gemini fails or reaches its limit, the on-device model answers.'
        : config.proxyEnabled
        ? 'Your server proxy. If it fails, the on-device model answers.'
        : 'On-device model, then rule-based coach';

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      bottomNavigationBar: const StudyNavBar(index: 1),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                const SectionHeader(title: 'Your profile'),
                Card(
                  child: RadioGroup<ProfileType>(
                    groupValue: profile,
                    onChanged: (value) async {
                      if (value == null) return;
                      await ref
                          .read(profileRepositoryProvider)
                          .saveProfile(value);
                      ref.invalidate(activeProfileProvider);
                    },
                    child: Column(
                      children: [
                        for (final p in ProfileType.values)
                          RadioListTile<ProfileType>(
                            value: p,
                            title: Text(
                              p.displayName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(p.description),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const SectionHeader(title: 'Reply language'),
                Card(
                  child: RadioGroup<ReplyLanguage>(
                    groupValue: a11y.replyLanguage,
                    onChanged: (value) async {
                      if (value == null) return;
                      notifier.setReplyLanguage(value);
                      await notifier.persist();
                    },
                    child: Column(
                      children: [
                        for (final language in ReplyLanguage.values)
                          RadioListTile<ReplyLanguage>(
                            value: language,
                            title: Text(
                              language.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(language.description),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const SectionHeader(title: 'Reading comfort'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Text size',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              '${(a11y.textScale * 100).toInt()}%',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: a11y.textScale,
                          min: 1.0,
                          max: 2.0,
                          divisions: 10,
                          label: '${(a11y.textScale * 100).toInt()}%',
                          onChangeEnd: (_) => notifier.persist(),
                          onChanged: notifier.setTextScale,
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest.withValues(
                              alpha: 0.5,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Sample text at ${(a11y.textScale * 100).toInt()}% size. Change line and letter spacing to match your reading comfort.',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              height: a11y.lineHeight,
                              letterSpacing: a11y.letterSpacing,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Line spacing',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              a11y.lineHeight.toStringAsFixed(2),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: a11y.lineHeight,
                          min: 1.3,
                          max: 2.0,
                          divisions: 14,
                          label: a11y.lineHeight.toStringAsFixed(2),
                          onChangeEnd: (_) => notifier.persist(),
                          onChanged: notifier.setLineHeight,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Letter spacing',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              a11y.letterSpacing.toStringAsFixed(1),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: a11y.letterSpacing,
                          min: 0,
                          max: 2,
                          divisions: 10,
                          label: a11y.letterSpacing.toStringAsFixed(1),
                          onChangeEnd: (_) => notifier.persist(),
                          onChanged: notifier.setLetterSpacing,
                        ),
                        const Divider(height: 22),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Reading ruler'),
                          subtitle: const Text(
                            'Show a movable band on chat replies to help keep your place.',
                          ),
                          value: a11y.readingRuler,
                          onChanged: (val) async {
                            notifier.setReadingRuler(val);
                            await notifier.persist();
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Focus mode'),
                          subtitle: const Text(
                            'Hide extra prompt buttons during study.',
                          ),
                          value: a11y.focusMode,
                          onChanged: (val) async {
                            notifier.setFocusMode(val);
                            await notifier.persist();
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Reduce motion'),
                          subtitle: const Text('Turn off extra animations.'),
                          value: a11y.reducedMotion,
                          onChanged: (val) async {
                            notifier.setReducedMotion(val);
                            await notifier.persist();
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Stronger outlines'),
                          subtitle: const Text(
                            'Draw darker borders around cards and buttons.',
                          ),
                          value: a11y.highContrast,
                          onChanged: (val) async {
                            notifier.setHighContrast(val);
                            await notifier.persist();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const SectionHeader(title: 'Account and sync'),
                Card(
                  child: ListTile(
                    leading: Icon(Icons.cloud_outlined, color: scheme.primary),
                    title: const Text('Sign in and sync — coming later'),
                    subtitle: const Text(
                      'Right now your chats stay on this device only. '
                      'Account sign-in and cloud backup are planned for a future update.',
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const SectionHeader(title: 'AI and privacy'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(
                          Icons.auto_awesome_outlined,
                          color: scheme.primary,
                        ),
                        title: const Text('Answer source'),
                        subtitle: Text(aiLabel),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.lock_outline,
                          color: scheme.primary,
                        ),
                        title: const Text('How your data is handled'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _showPrivacy,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.info_outline,
                          color: scheme.primary,
                        ),
                        title: const Text('About NeuroScript AI'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _showAbout,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _confirmDeleteAll,
                  icon: const Icon(Icons.delete_forever),
                  label: const Text('Delete all local data'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
