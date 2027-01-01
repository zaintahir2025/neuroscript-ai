// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/library/study_set_screen.dart
//
// Opens one saved study set (flashcards, quiz or mind map) from the library.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/study_repository.dart';
import '../providers.dart';
import 'study_players.dart';

class StudySetScreen extends ConsumerWidget {
  const StudySetScreen({super.key, required this.setId});
  final String setId;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Delete this study set?'),
        content: const Text(
          'It will be removed from this device. If you are signed in, the deletion is also sent to your cloud data on the next sync.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final owner = ref.read(dataOwnerProvider);
    await ref.read(studyRepositoryProvider).deleteStudySet(setId, owner);
    ref.invalidate(studySetsProvider);
    await ref.read(autoSyncProvider).trigger();
    if (context.mounted) context.pop();
  }

  Future<void> _saveAttempt(
    WidgetRef ref,
    StudySet set,
    int correct,
    int total,
  ) async {
    final owner = ref.read(dataOwnerProvider);
    final payload = Map<String, dynamic>.from(set.payload);
    payload['lastCheck'] = {
      'correct': correct,
      'total': total,
      'at': DateTime.now().toIso8601String(),
    };
    await ref
        .read(studyRepositoryProvider)
        .saveStudySet(
          setId: set.id,
          ownerId: owner,
          type: set.type,
          title: set.title,
          payload: payload,
          source: set.source,
        );
    ref.invalidate(studySetsProvider);
    ref.invalidate(studySetProvider(setId));
    await ref.read(autoSyncProvider).trigger();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(studySetProvider(setId));
    return Scaffold(
      appBar: AppBar(
        title: Text(
          async.value?.title ?? 'Study set',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (async.value != null)
            IconButton(
              tooltip: 'Delete study set',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(context, ref),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Could not open this study set. Try again.'),
                ),
              ),
              data: (set) {
                if (set == null) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'This study set was deleted or is not available.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () => context.go('/library'),
                            child: const Text('Open library'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                switch (set.type) {
                  case 'flashcards':
                    return FlashcardPlayer(items: set.flashcards);
                  case 'quiz':
                    return QuizPlayer(
                      items: set.quiz,
                      onFinished: (correct, total) =>
                          _saveAttempt(ref, set, correct, total),
                    );
                  case 'mindmap':
                    final map = set.mindMap;
                    if (map == null) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('This mind map has no content.'),
                        ),
                      );
                    }
                    return MindMapView(root: map);
                  default:
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('This study set type is not supported.'),
                      ),
                    );
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}
