// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: lib/features/ocr_review/ocr_review_screen.dart
//
// Description:
//   OCR Line Review and Editing Screen (FR-04).
//   Permits students to inspect, edit, merge, insert, delete, and reorder
//   1-based numbered lines before confirming the transcript.
//
// Key Concepts:
//   - Isolate Preprocessing & ML Kit Pipeline: Runs `ImagePreprocessor` in a
//     background isolate and `OcrService` on-device to produce 1-based lines.
//   - SHA-256 Deduplication: Computes `DocumentHash.compute` on the confirmed
//     transcript and checks `NoteRepository` to avoid duplicate storage.
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/document_hash.dart';
import '../../core/widgets/app_button.dart';
import '../../data/models/ocr_models.dart';
import '../../services/image_preprocessor.dart';
import '../../services/ocr_service.dart';
import '../providers.dart';

class OcrReviewScreen extends ConsumerStatefulWidget {
  const OcrReviewScreen({
    super.key,
    this.capturedPages = const [],
    this.initialLines,
  });

  /// Raw photo bytes captured in the camera session.
  final List<Uint8List> capturedPages;

  /// Optional pre-extracted lines (useful for testing or direct text injection).
  final List<OcrLine>? initialLines;

  @override
  ConsumerState<OcrReviewScreen> createState() => _OcrReviewScreenState();
}

class _OcrReviewScreenState extends ConsumerState<OcrReviewScreen> {
  final List<OcrLine> _lines = [];
  bool _isLoading = true;
  String _statusMessage = 'Enhancing images and transcribing handwriting...';
  String? _processingError;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _processInput();
  }

  Future<void> _processInput() async {
    if (widget.initialLines != null && widget.initialLines!.isNotEmpty) {
      setState(() {
        _lines.addAll(widget.initialLines!);
        _isLoading = false;
      });
      return;
    }

    if (widget.capturedPages.isEmpty) {
      setState(() {
        _processingError = 'No captured pages were provided.';
        _isLoading = false;
      });
      return;
    }

    try {
      final isNativeMobile =
          defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS;

      if (!isNativeMobile) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _statusMessage = '';
          _processingError =
              'On Desktop testing environments, camera text recognition is not available. '
              'You can paste notes or questions directly, load demo exam notes, or add lines manually.';
        });
        return;
      }

      // 1. Preprocess the captured pages in a background isolate.
      setState(
        () =>
            _statusMessage = 'Stage 1: Enhancing image contrast & deskewing...',
      );
      const preprocessor = ImagePreprocessor();
      final processedPages = <Uint8List>[];

      for (final raw in widget.capturedPages) {
        try {
          final res = await preprocessor.preprocess(raw);
          processedPages.add(res.processedBytes);
        } on Exception catch (e) {
          debugPrint('Preprocessing fallback: $e');
          processedPages.add(raw);
        }
      }

      // 2. Transcribe lines
      setState(
        () => _statusMessage =
            'Stage 2: Transcribing handwritten lines (ML Kit)...',
      );
      const ocrService = OcrService();
      final ocrResult = await ocrService.processPages(
        processedPages,
        fallbackRawPages: widget.capturedPages,
      );

      if (!mounted) return;
      setState(() {
        _lines.addAll(ocrResult.lines);
        _isLoading = false;
      });

      if (_lines.isEmpty) {
        setState(() {
          _processingError = 'No text detected in the captured photo. Please ensure good lighting and contrast, or paste/add lines manually.';
        });
      }
    } on Object catch (e) {
      debugPrint('OCR pipeline error: $e');
      if (mounted) {
        setState(() {
          _processingError = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _pasteNoteDialog() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.paste, color: Colors.blue),
            SizedBox(width: 8),
            Text('Paste Notes or Exam Text'),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste typed text, exam questions, or lecture notes. Each non-empty line will become a numbered line.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 8,
                decoration: const InputDecoration(
                  hintText:
                      '1. Mitochondria generate cellular ATP energy\n'
                      '2. Chloroplasts synthesize glucose via photosynthesis\n'
                      '3. Ribosomes assemble amino acids into proteins',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.check),
            label: const Text('Import Lines'),
            onPressed: () {
              final text = controller.text.trim();
              if (text.isNotEmpty) Navigator.of(ctx).pop(text);
            },
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      const ocrService = OcrService();
      final parsed = ocrService.parseRawTranscript(result);
      setState(() {
        _lines.addAll(parsed.lines);
        _renumberLines();
        _processingError = null;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported ${parsed.lines.length} lines.')),
      );
    }
  }

  void _loadSampleExamLines() {
    const sampleText =
        '1. Cellular Respiration and Energy Production in Biology\n'
        '2. Glycolysis breaks down glucose into two pyruvate molecules in cytoplasm\n'
        '3. The Krebs cycle produces NADH, FADH2, and 2 ATP molecules in mitochondria\n'
        '4. The Electron Transport Chain produces 28 to 32 ATP using oxygen as the final acceptor\n'
        '5. Formula: C6H12O6 + 6O2 -> 6CO2 + 6H2O + 36 ATP';
    const ocrService = OcrService();
    final parsed = ocrService.parseRawTranscript(sampleText);
    setState(() {
      _lines.clear();
      _lines.addAll(parsed.lines);
      _processingError = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Loaded sample biology exam notes.')),
    );
  }

  void _renumberLines() {
    for (var i = 0; i < _lines.length; i++) {
      _lines[i] = _lines[i].copyWith(lineNumber: i + 1);
    }
  }

  void _editLine(int index) async {
    final line = _lines[index];
    final controller = TextEditingController(text: line.text);

    final updatedText = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit Line ${line.lineNumber}'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Line Content',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (updatedText != null && updatedText.isNotEmpty) {
      setState(() {
        _lines[index] = line.copyWith(text: updatedText);
      });
    }
  }

  void _mergeWithNext(int index) {
    if (index >= _lines.length - 1) return;
    final current = _lines[index];
    final next = _lines[index + 1];

    setState(() {
      _lines[index] = current.copyWith(text: '${current.text} ${next.text}');
      _lines.removeAt(index + 1);
      _renumberLines();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Merged line ${current.lineNumber} and ${next.lineNumber}.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _addNewLine([int? insertIndex]) async {
    final controller = TextEditingController();
    final targetIndex = insertIndex ?? _lines.length;
    final displayNum = targetIndex + 1;

    final newText = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add New Line $displayNum'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Text Content',
            hintText: 'Enter text omitted during OCR scan...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Add Line'),
          ),
        ],
      ),
    );

    if (newText != null && newText.isNotEmpty) {
      setState(() {
        _lines.insert(
          targetIndex,
          OcrLine(lineNumber: displayNum, text: newText),
        );
        _renumberLines();
      });
    }
  }

  void _deleteLine(int index) {
    final removed = _lines[index];
    setState(() {
      _lines.removeAt(index);
      _renumberLines();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted line ${removed.lineNumber}.'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            setState(() {
              _lines.insert(index, removed);
              _renumberLines();
            });
          },
        ),
      ),
    );
  }

  Future<void> _confirmTranscript() async {
    if (_lines.isEmpty || _lines.every((line) => line.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add transcript text before confirming.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final rawNoteText = _lines.map((line) => line.text.trim()).join('\n');
      final noteHash = DocumentHash.compute(rawNoteText);
      final noteRepository = ref.read(noteRepositoryProvider);
      final existingNoteId = await noteRepository.getNoteIdByHash(noteHash);

      if (existingNoteId == null) {
        await noteRepository.saveNote(
          rawOcrText: rawNoteText,
          documentHash: noteHash,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existingNoteId == null
                ? 'Transcript confirmed and saved.'
                : 'This transcript was already saved.',
          ),
        ),
      );

      final router = GoRouter.maybeOf(context);
      if (router != null) {
        context.go('/library');
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } on Exception catch (error) {
      debugPrint('Transcript save failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save transcript: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('OCR Transcription')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 24),
                Text(
                  _statusMessage,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Preparing each page and running on-device text recognition...',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Review OCR Lines'),
        actions: [
          IconButton(
            icon: const Icon(Icons.paste),
            tooltip: 'Paste Notes or Questions',
            onPressed: () => _pasteNoteDialog(),
          ),
          IconButton(
            icon: const Icon(Icons.school_outlined),
            tooltip: 'Load Demo Exam Note',
            onPressed: () => _loadSampleExamLines(),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add Line',
            onPressed: () => _addNewLine(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              children: [
                // Header Info Banner
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  color: colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.5,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.edit_note, color: colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_lines.length} Numbered Lines Transcribed',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Verify accuracy, edit typos, merge split lines, or reorder before compiling.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Numbered Lines Reorderable List
                Expanded(
                  child: _lines.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.document_scanner_outlined,
                                  size: 64,
                                  color: colorScheme.primary,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No Text Lines Transcribed Yet',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 520,
                                  ),
                                  child: Text(
                                    _processingError ?? 'On-device scanner did not detect text. You can paste notes directly, load demo exam notes, or add lines manually.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 10,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    FilledButton.icon(
                                      onPressed: () => _pasteNoteDialog(),
                                      icon: const Icon(Icons.paste),
                                      label: const Text(
                                        'Paste Notes / Questions',
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _loadSampleExamLines(),
                                      icon: const Icon(Icons.school_outlined),
                                      label: const Text('Load Demo Exam Note'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _addNewLine(),
                                      icon: const Icon(Icons.add),
                                      label: const Text('Add Line Manually'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        )
                      : ReorderableListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          itemCount: _lines.length,
                          onReorderItem: (oldIndex, newIndex) {
                            setState(() {
                              final item = _lines.removeAt(oldIndex);
                              _lines.insert(newIndex, item);
                              _renumberLines();
                            });
                          },
                          itemBuilder: (context, index) {
                            final line = _lines[index];
                            return Card(
                              key: ValueKey('line_${line.lineNumber}_$index'),
                              margin: const EdgeInsets.only(bottom: 8),
                              elevation: 1,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Line Number Badge
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colorScheme.primary.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'L${line.lineNumber}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),

                                    // Text Content
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => _editLine(index),
                                        child: Semantics(
                                          button: true,
                                          label:
                                              'Edit line ${line.lineNumber}: ${line.text}',
                                          child: ExcludeSemantics(
                                            child: Text(
                                              line.text,
                                              style: theme.textTheme.bodyLarge
                                                  ?.copyWith(
                                                    height: 1.5,
                                                    color:
                                                        colorScheme.onSurface,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Actions (Edit, Merge, Delete)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(
                                            Icons.edit,
                                            size: 18,
                                          ),
                                          tooltip:
                                              'Edit line ${line.lineNumber}',
                                          onPressed: () => _editLine(index),
                                        ),
                                        if (index < _lines.length - 1)
                                          IconButton(
                                            icon: const Icon(
                                              Icons.merge_type,
                                              size: 18,
                                            ),
                                            tooltip: 'Merge with next line',
                                            onPressed: () =>
                                                _mergeWithNext(index),
                                          ),
                                        IconButton(
                                          icon: Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                            color: colorScheme.error,
                                          ),
                                          tooltip: 'Delete line',
                                          onPressed: () => _deleteLine(index),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),

                // Bottom Confirmation Bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 8,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: AppButton(
                    label: _isSaving
                        ? 'Saving Transcript...'
                        : 'Confirm Transcript (${_lines.length} lines)',
                    isLoading: _isSaving,
                    onPressed: _lines.isNotEmpty && !_isSaving
                        ? _confirmTranscript
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
