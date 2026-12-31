// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/home/home_screen.dart
//
// Personalized home dashboard. Shows real saved material and quick actions.
// No invented statistics or decorative cards.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/profile_type.dart';
import '../../core/widgets/section_header.dart';
import '../../services/local_llm.dart';
import '../common/ai_setup_sheet.dart';
import '../common/study_nav.dart';
import '../providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _creating = false;

  Future<void> _newChat({String? prompt}) async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final profile =
          ref.read(activeProfileProvider).value ?? ProfileType.general;
      final owner = ref.read(dataOwnerProvider);
      final id = await ref
          .read(chatRepositoryProvider)
          .createSession(profile: profile.name, ownerId: owner);
      ref.invalidate(chatSessionsProvider);
      if (mounted) {
        await context.push('/chat/$id', extra: prompt);
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not start a chat. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(chatSessionsProvider);
    ref.invalidate(notesProvider);
    ref.invalidate(studySetsProvider);
    ref.invalidate(accountProfileProvider);
    await Future.wait([
      ref.read(chatSessionsProvider.future),
      ref.read(notesProvider.future),
      ref.read(studySetsProvider.future),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final profile = ref.watch(accountProfileProvider).asData?.value;
    final sessions = ref.watch(chatSessionsProvider).asData?.value ?? const [];
    final notes = ref.watch(notesProvider).asData?.value ?? const [];
    final sets = ref.watch(studySetsProvider).asData?.value ?? const [];
    final a11y = ref.watch(accessibilityPreferencesProvider);
    final a11yNotifier = ref.read(accessibilityPreferencesProvider.notifier);
    final modelManager = ref.watch(localModelManagerProvider);
    final userId = ref.watch(currentUserIdProvider);
    final name = profile?.displayName.trim() ?? '';
    final greetingName = name.isEmpty ? 'learner' : name;
    final flashcardDecks = sets.where((s) => s.type == 'flashcards').length;
    final quizzes = sets.where((s) => s.type == 'quiz').length;
    final maps = sets.where((s) => s.type == 'mindmap').length;
    final modelReady = modelManager.status.state == LocalModelState.ready;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/branding/app_icon_512.png',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.psychology, size: 26),
              ),
            ),
            const SizedBox(width: 10),
            const Text('NeuroScript AI'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: const StudyNavBar(index: 0),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  Text(
                    'Hello, $greetingName',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    userId == null
                        ? 'What would you like to study today? Your data stays on this device.'
                        : 'What would you like to study today? Your data syncs when you tap Sync now.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Material(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(24),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _creating ? null : () => _newChat(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.auto_awesome,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Start a new AI chat',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            modelReady || ref.watch(cloudAiReadyProvider)
                                ? Icons.check_circle_outline
                                : Icons.offline_bolt_outlined,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              ref.watch(cloudAiReadyProvider)
                                  ? 'Cloud AI is ready.'
                                  : modelReady
                                  ? 'Offline model is ready.'
                                  : 'AI setup: cloud AI is off and the offline model is not ready. The rule-based coach still works.',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          TextButton(
                            onPressed: () => showAiSetup(context, ref),
                            child: const Text('AI setup'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const SectionHeader(title: 'Continue studying'),
                  if (sessions.isEmpty)
                    const _EmptyHint(
                      icon: Icons.chat_bubble_outline,
                      title: 'No chats yet',
                      text: 'Start a new chat and send your notes as text, a PDF or a photo.',
                    )
                  else
                    for (final session in sessions.take(2))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            leading: Icon(
                              Icons.chat_bubble_outline,
                              color: scheme.primary,
                            ),
                            title: Text(
                              session.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              session.preview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push('/chat/${session.id}'),
                          ),
                        ),
                      ),
                  if (sessions.length > 2)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => context.go('/chats'),
                        child: const Text('See all chats'),
                      ),
                    ),
                  const SizedBox(height: 12),
                  const SectionHeader(title: 'Quick actions'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: Icon(
                          Icons.note_add_outlined,
                          size: 18,
                          color: scheme.primary,
                        ),
                        label: const Text('New note'),
                        onPressed: () => context.push('/library/new_note'),
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.upload_file_outlined,
                          size: 18,
                          color: scheme.primary,
                        ),
                        label: const Text('Import notes'),
                        onPressed: () => context.push('/library/new_note'),
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.style_outlined,
                          size: 18,
                          color: scheme.primary,
                        ),
                        label: const Text('Make flashcards'),
                        onPressed: () => _newChat(prompt: 'Make flashcards'),
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.quiz_outlined,
                          size: 18,
                          color: scheme.primary,
                        ),
                        label: const Text('Quiz me'),
                        onPressed: () => _newChat(prompt: 'Quiz me'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader(title: 'Your study library'),
                  Row(
                    children: [
                      Expanded(
                        child: _CountCard(
                          icon: Icons.sticky_note_2_outlined,
                          label: 'Notes',
                          count: notes.length,
                          onTap: () => context.go('/library'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CountCard(
                          icon: Icons.style_outlined,
                          label: 'Flashcards',
                          count: flashcardDecks,
                          onTap: () => context.go('/library'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _CountCard(
                          icon: Icons.quiz_outlined,
                          label: 'Quizzes',
                          count: quizzes,
                          onTap: () => context.go('/library'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CountCard(
                          icon: Icons.account_tree_outlined,
                          label: 'Mind maps',
                          count: maps,
                          onTap: () => context.go('/library'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader(title: 'Reading comfort'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Text size ${(a11y.textScale * 100).toInt()}%',
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Make text smaller',
                                icon: const Icon(Icons.text_decrease),
                                onPressed: a11y.textScale <= 1.0
                                    ? null
                                    : () async {
                                        a11yNotifier.setTextScale(
                                          (a11y.textScale - 0.1).clamp(
                                            1.0,
                                            2.0,
                                          ),
                                        );
                                        await a11yNotifier.persist();
                                      },
                              ),
                              IconButton(
                                tooltip: 'Make text bigger',
                                icon: const Icon(Icons.text_increase),
                                onPressed: a11y.textScale >= 2.0
                                    ? null
                                    : () async {
                                        a11yNotifier.setTextScale(
                                          (a11y.textScale + 0.1).clamp(
                                            1.0,
                                            2.0,
                                          ),
                                        );
                                        await a11yNotifier.persist();
                                      },
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilterChip(
                                label: const Text('Reading ruler'),
                                selected: a11y.readingRuler,
                                onSelected: (value) async {
                                  a11yNotifier.setReadingRuler(value);
                                  await a11yNotifier.persist();
                                },
                              ),
                              FilterChip(
                                label: const Text('Focus mode'),
                                selected: a11y.focusMode,
                                onSelected: (value) async {
                                  a11yNotifier.setFocusMode(value);
                                  await a11yNotifier.persist();
                                },
                              ),
                              FilterChip(
                                label: const Text('Reduce motion'),
                                selected: a11y.reducedMotion,
                                onSelected: (value) async {
                                  a11yNotifier.setReducedMotion(value);
                                  await a11yNotifier.persist();
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          TextButton.icon(
                            onPressed: () => context.push('/settings'),
                            icon: const Icon(Icons.tune),
                            label: const Text('All reading settings'),
                          ),
                        ],
                      ),
                    ),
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

class _CountCard extends StatelessWidget {
  const _CountCard({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      label,
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({
    required this.icon,
    required this.title,
    required this.text,
  });
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: scheme.primary, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 3),
                  Text(text, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
