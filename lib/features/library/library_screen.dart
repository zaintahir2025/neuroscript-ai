// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/library/library_screen.dart
//
// Study Library: saved notes and interactive study sets (flashcards, quizzes,
// mind maps). All material is stored locally in the encrypted database.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/section_header.dart';
import '../../data/repositories/study_repository.dart';
import '../common/study_nav.dart';
import '../providers.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _search = TextEditingController();
  String _query = '';
  String _filter = 'all';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(String text) {
    if (_query.trim().isEmpty) return true;
    return text.toLowerCase().contains(_query.trim().toLowerCase());
  }

  Future<void> _refresh() async {
    ref.invalidate(notesProvider);
    ref.invalidate(studySetsProvider);
    await Future.wait([
      ref.read(notesProvider.future),
      ref.read(studySetsProvider.future),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final notesAsync = ref.watch(notesProvider);
    final setsAsync = ref.watch(studySetsProvider);
    final notes = notesAsync.asData?.value ?? const <Note>[];
    final sets = setsAsync.asData?.value ?? const <StudySet>[];
    final loading =
        (notesAsync.isLoading && !notesAsync.hasValue) ||
        (setsAsync.isLoading && !setsAsync.hasValue);

    final filteredNotes = _filter == 'all' || _filter == 'notes'
        ? notes.where((n) => _matches('${n.title} ${n.content}')).toList()
        : <Note>[];
    final filteredSets = _filter == 'all'
        ? sets.where((s) => _matches('${s.title} ${s.type}')).toList()
        : sets.where((s) => s.type == _filter && _matches(s.title)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Study Library')),
      bottomNavigationBar: const StudyNavBar(index: 2),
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
                  TextField(
                    controller: _search,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Search notes and study sets',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (value, label) in const [
                        ('all', 'All'),
                        ('notes', 'Notes'),
                        ('flashcards', 'Flashcards'),
                        ('quiz', 'Quizzes'),
                        ('mindmap', 'Mind maps'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: _filter == value,
                          onSelected: (_) => setState(() => _filter = value),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => context.push('/library/new_note'),
                        icon: const Icon(Icons.note_add_outlined),
                        label: const Text('New note'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.push('/chats'),
                        icon: const Icon(Icons.auto_awesome_outlined),
                        label: const Text('Make material in chat'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else ...[
                    if (_filter == 'all' || _filter == 'notes') ...[
                      SectionHeader(title: 'Notes (${filteredNotes.length})'),
                      if (filteredNotes.isEmpty)
                        _EmptyCard(
                          icon: Icons.sticky_note_2_outlined,
                          title: notes.isEmpty
                              ? 'No saved notes yet'
                              : 'No notes match your search',
                          text: notes.isEmpty
                              ? 'Tap "New note" to type notes, or import a PDF or photo. The app reads the text on your device.'
                              : 'Try a different search word.',
                        )
                      else
                        for (final note in filteredNotes)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Card(
                              child: ListTile(
                                leading: Icon(
                                  Icons.sticky_note_2_outlined,
                                  color: scheme.primary,
                                ),
                                title: Text(
                                  note.title.isEmpty
                                      ? 'Untitled note'
                                      : note.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${note.source} · ${note.content.trim().replaceAll(RegExp(r'\s+'), ' ')}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () =>
                                    context.push('/library/note/${note.id}'),
                              ),
                            ),
                          ),
                      const SizedBox(height: 12),
                    ],
                    if (_filter != 'notes') ...[
                      SectionHeader(
                        title: 'Study sets (${filteredSets.length})',
                      ),
                      if (filteredSets.isEmpty)
                        _EmptyCard(
                          icon: Icons.style_outlined,
                          title: sets.isEmpty
                              ? 'No study sets yet'
                              : 'No study sets match',
                          text: sets.isEmpty
                              ? 'Ask the assistant for flashcards, a quiz or a mind map, then tap "Save to library" on the reply.'
                              : 'Try a different search word or filter.',
                        )
                      else
                        for (final set in filteredSets)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Card(
                              child: ListTile(
                                leading: Icon(switch (set.type) {
                                  'flashcards' => Icons.style_outlined,
                                  'quiz' => Icons.quiz_outlined,
                                  _ => Icons.account_tree_outlined,
                                }, color: scheme.primary),
                                title: Text(
                                  set.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(_setSubtitle(set)),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () =>
                                    context.push('/library/set/${set.id}'),
                              ),
                            ),
                          ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _setSubtitle(StudySet set) {
    final label = switch (set.type) {
      'flashcards' => '${set.flashcards.length} cards',
      'quiz' => '${set.quiz.length} questions',
      'mindmap' => 'Mind map',
      _ => 'Study set',
    };
    final check = set.payload['lastCheck'];
    if (check is Map && check['correct'] is num && check['total'] is num) {
      return '$label · last check ${check['correct']}/${check['total']}';
    }
    return label;
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: scheme.primary, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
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
