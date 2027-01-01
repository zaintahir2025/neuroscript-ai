// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/library/note_editor_screen.dart
//
// Create, edit, read aloud and delete one study note. A note can be typed,
// imported from a PDF or read from a photo with on-device OCR. The student
// reviews the extracted text before saving.
// ============================================================================

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/models/profile_type.dart';
import '../../services/image_text_ocr.dart';
import '../../services/pdf_extractor.dart';
import '../common/read_aloud.dart';
import '../providers.dart';

class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, this.noteId});
  final String? noteId;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  final _title = TextEditingController();
  final _content = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _importing = false;
  bool _missing = false;
  String _source = 'typed';
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = widget.noteId;
    if (id == null) {
      setState(() => _loading = false);
      return;
    }
    final owner = ref.read(dataOwnerProvider);
    final note = await ref.read(studyRepositoryProvider).getNote(id, owner);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (note == null) {
        _missing = true;
      } else {
        _title.text = note.title;
        _content.text = note.content;
        _source = note.source;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_content.text.trim().isEmpty) {
      setState(() => _error = 'Write or import some notes before saving.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final owner = ref.read(dataOwnerProvider);
      final id = await ref
          .read(studyRepositoryProvider)
          .saveNote(
            noteId: widget.noteId,
            ownerId: owner,
            title: _title.text.trim().isEmpty
                ? _content.text.trim().split('\n').first
                : _title.text.trim(),
            content: _content.text.trim(),
            source: _source,
          );
      ref.invalidate(notesProvider);
      ref.invalidate(noteProvider(id));
      await ref.read(autoSyncProvider).trigger();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Note saved on this device.')),
      );
      if (widget.noteId == null) {
        context.pushReplacement('/library/note/$id');
      }
    } on Object {
      if (mounted) {
        setState(() => _error = 'Could not save this note. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final id = widget.noteId;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Delete this note?'),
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
    if (ok != true) return;
    final owner = ref.read(dataOwnerProvider);
    await ref.read(studyRepositoryProvider).deleteNote(id, owner);
    ref.invalidate(notesProvider);
    await ref.read(autoSyncProvider).trigger();
    if (mounted) context.pop();
  }

  Future<void> _askAssistant() async {
    final text = _content.text.trim();
    if (text.isEmpty) return;
    final owner = ref.read(dataOwnerProvider);
    final profile =
        ref.read(activeProfileProvider).value ?? ProfileType.general;
    final id = await ref
        .read(chatRepositoryProvider)
        .createSession(profile: profile.name, ownerId: owner);
    ref.invalidate(chatSessionsProvider);
    if (mounted) {
      await context.push(
        '/chat/$id',
        extra:
            'Break down my notes:\n\n${text.length > 2800 ? '${text.substring(0, 2800)}…' : text}',
      );
    }
  }

  Future<void> _import() async {
    if (_importing) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Import notes',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Choose an image'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Choose a PDF'),
              onTap: () => Navigator.pop(ctx, 'pdf'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      String text = '';
      String title = '';
      String source = 'typed';
      if (choice == 'pdf') {
        const pdfGroup = XTypeGroup(
          label: 'PDF',
          extensions: ['pdf'],
          mimeTypes: ['application/pdf'],
          uniformTypeIdentifiers: ['com.adobe.pdf'],
        );
        final file = await openFile(acceptedTypeGroups: [pdfGroup]);
        if (file == null) return;
        final bytes = await file.readAsBytes();
        final extracted = const PdfExtractor().extract(bytes);
        text = extracted.text;
        title = file.name.replaceAll(
          RegExp(r'\.pdf$', caseSensitive: false),
          '',
        );
        source = 'pdf';
      } else {
        final picked = await ImagePicker().pickImage(
          source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
          imageQuality: 88,
          maxWidth: 2000,
        );
        if (picked == null) return;
        text = await const ImageTextOcr().extractFromFile(picked.path);
        title = picked.name;
        source = 'photo';
      }
      if (!mounted) return;
      if (text.trim().isEmpty) {
        setState(
          () => _error =
              'No readable text was found. Try a clearer photo or a text PDF.',
        );
        return;
      }
      setState(() {
        _title.text = title.isEmpty ? 'Imported note' : title;
        _content.text = text.trim();
        _source = source;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Check the text, fix mistakes, then tap Save note.'),
        ),
      );
    } on Object {
      if (mounted) {
        setState(
          () => _error =
              'Could not read this file. Check permission and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canSave = !_saving && !_loading && _content.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.noteId == null ? 'New note' : 'Edit note'),
        actions: [
          IconButton(
            tooltip: 'Read aloud',
            icon: const Icon(Icons.volume_up_outlined),
            onPressed: _content.text.trim().isEmpty
                ? null
                : () => showDialog<void>(
                    context: context,
                    builder: (_) => ReadAloudSheet(_content.text),
                  ),
          ),
          if (widget.noteId != null)
            IconButton(
              tooltip: 'Delete note',
              icon: const Icon(Icons.delete_outline),
              onPressed: _saving ? null : _delete,
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _missing
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('This note is not available.'),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () => context.go('/library'),
                            child: const Text('Open library'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
                    children: [
                      TextField(
                        controller: _title,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Title',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _content,
                        minLines: 8,
                        maxLines: null,
                        maxLength: 200000,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Notes',
                          hintText:
                              'Type your notes here, or import a PDF or photo.',
                          alignLabelWithHint: true,
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _error!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: canSave ? _save : null,
                            icon: _saving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined),
                            label: const Text('Save note'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _importing ? null : _import,
                            icon: _importing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.upload_file_outlined),
                            label: const Text('Import PDF or photo'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _content.text.trim().isEmpty
                                ? null
                                : _askAssistant,
                            icon: const Icon(Icons.auto_awesome_outlined),
                            label: const Text(
                              'Ask assistant about these notes',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
