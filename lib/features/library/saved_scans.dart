import 'package:drift/drift.dart' show OrderingTerm, StringExpressionOperators;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/database/database.dart';
import '../../data/models/lesson_model.dart';
import '../../data/models/ocr_models.dart';
import '../../services/local_lesson_generator.dart';
import '../../services/proxy_service.dart';
import '../providers.dart';
import '../common/read_aloud.dart';

final savedScansProvider = StreamProvider.autoDispose((ref) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.sourceNotes)
        ..where((n) => n.noteId.like('note!_%', escapeChar: '!'))
        ..orderBy([
          (n) => OrderingTerm.desc(n.createdAt),
          (n) => OrderingTerm.desc(n.noteId),
        ]))
      .watch();
});

class SavedScans extends ConsumerWidget {
  const SavedScans({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Saved scans')),
      body: SafeArea(
        child: ref
            .watch(savedScansProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(savedScansProvider),
                  child: const Text('Retry loading scans'),
                ),
              ),
              data: (notes) => notes.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Your scans will appear here after you confirm the text.',
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: notes.length,
                      itemBuilder: (context, index) {
                        final note = notes[index];
                        return ListTile(
                          title: Text(
                            note.rawOcrText.split('\n').first,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            MaterialLocalizations.of(context)
                                .formatMediumDate(note.createdAt),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              context.push('/library/scans/read', extra: note),
                        );
                      },
                    ),
            ),
      ),
    );
  }
}

class ScanReader extends ConsumerStatefulWidget {
  const ScanReader({super.key, required this.note});
  final SourceNote note;
  @override
  ConsumerState<ScanReader> createState() => _ScanReaderState();
}

class _ScanReaderState extends ConsumerState<ScanReader> {
  bool busy = false;
  String? message;

  Future<void> openOrGenerate({bool deviceOnly = false}) async {
    final note = widget.note;
    final repo = ref.read(lessonRepositoryProvider);
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final existing = await repo.getLessonsByNoteId(note.noteId);
      if (!mounted) return;
      if (existing.isNotEmpty) {
        await context.push('/lesson/${existing.first.lessonId}');
        return;
      }
      final profile = await ref.read(activeProfileProvider.future);
      if (!mounted) return;
      final profileName = profile?.displayName ?? 'Dyslexia';
      final config = ref.read(appConfigProvider);
      final lines = note.rawOcrText.split('\n');
      final ocrLines = [
        for (var i = 0; i < lines.length; i++)
          OcrLine(lineNumber: i + 1, text: lines[i]),
      ];

      final LessonModel lesson;
      if (config.demoEnabled && !deviceOnly) {
        final host = Uri.parse(config.proxyBaseUrl).host;
        final consent = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: const Text('Create a lesson online?'),
            content: Text(
              'Send this text, its hash, your $profileName preset and an installation ID to $host. Photos stay on this device. The server may send your text to Google Gemini. Remove personal details first. AI can make mistakes. Check the cards against your notes.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep private'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Send and generate'),
              ),
            ],
          ),
        );
        if (consent != true || !mounted) return;
        final service = await ref.read(proxyServiceProvider.future);
        if (!mounted) return;
        lesson = await service.generateLesson(
          noteHash: note.documentHash,
          profileName: profileName,
          ocrLines: ocrLines,
        );
      } else {
        lesson = const LocalLessonGenerator().generate(
          ocrLines: ocrLines,
          profileName: profileName,
        );
      }
      if (!mounted) return;
      final id = await repo.saveLesson(noteId: note.noteId, lesson: lesson);
      if (!mounted) return;
      ref.invalidate(allLessonsProvider);
      ref.invalidate(schedulerMetricsProvider);
      await context.push('/lesson/$id');
    } on RateLimitException catch (e) {
      message = 'Please try again in ${e.retryAfterSeconds} seconds.';
    } on ProxyException catch (e) {
      message = switch (e.errorCode) {
        'TIMEOUT' => 'The server took too long. Try again.',
        'NETWORK_ERROR' => 'Check your connection and try again.',
        'INVALID_RESPONSE' =>
          'The online lesson was incomplete. No cards were added.',
        'INVALID_INPUT' => 'Check the note length and try a shorter scan.',
        _ => 'The lesson service is unavailable. Try again later.',
      };
    } on Exception {
      message = 'Could not open the lesson. Your scan is still saved.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    if (busy && config.demoEnabled) {
      ref.watch(proxyServiceProvider);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved scan'),
        actions: [ReadAloud(widget.note.rawOcrText)],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            FilledButton.icon(
              onPressed: busy ? null : openOrGenerate,
              icon: const Icon(Icons.school_outlined),
              label: Text(
                busy
                    ? 'Preparing flashcards & mind map…'
                    : 'Open or create Flashcards & Mind Map',
              ),
            ),
            if (config.demoEnabled)
              OutlinedButton.icon(
                onPressed: busy ? null : () => openOrGenerate(deviceOnly: true),
                icon: const Icon(Icons.offline_pin_outlined),
                label: const Text('Open or make offline study cards'),
              ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Semantics(liveRegion: true, child: Text(message!)),
            ],
            const SizedBox(height: 16),
            SelectableText(
              widget.note.rawOcrText,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(height: 1.65),
            ),
          ],
        ),
      ),
    );
  }
}
