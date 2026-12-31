// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/chat/chat_screen.dart
//
// Chat screen. It looks and works like a modern chat assistant. History saves
// by itself on the device. The student can send text, a PDF, or a photo.
// ============================================================================

import 'dart:async';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/models/profile_type.dart';
import '../../core/widgets/chat_bubble.dart';
import '../../core/widgets/study_message.dart';
import '../../data/repositories/chat_repository.dart';
import '../../services/ai_chat_service.dart';
import '../../services/image_text_ocr.dart';
import '../../services/local_llm.dart';
import '../../services/pdf_extractor.dart';
import '../../services/study_material_parser.dart';
import '../common/ai_setup_sheet.dart';
import '../common/dictation.dart';
import '../common/read_aloud.dart';
import '../providers.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.sessionId, this.initialPrompt});
  final String sessionId;
  final String? initialPrompt;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<ChatAttachment> _pending = [];
  final List<ChatMessage> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _attaching = false;
  bool _listening = false;
  bool _sentInitial = false;
  String? _attachmentStatus;
  String? _error;
  String? _title;
  double? _rulerY;

  @override
  void initState() {
    super.initState();
    _input.addListener(_onInputChanged);
    _load();
  }

  @override
  void dispose() {
    _input.removeListener(_onInputChanged);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      final repo = ref.read(chatRepositoryProvider);
      final messages = await repo.getMessages(widget.sessionId);
      final title = await repo.getSessionTitle(widget.sessionId);
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(messages);
        _title = title;
        _loading = false;
      });
      _scrollToBottom(animate: false);
      final prompt = widget.initialPrompt;
      if (prompt != null &&
          prompt.trim().isNotEmpty &&
          messages.isEmpty &&
          !_sentInitial) {
        _sentInitial = true;
        await _send(prompt);
      }
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not open this chat. Go back and try again.';
      });
    }
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final target = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else {
        _scroll.jumpTo(target);
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (_sending || _attaching) return;
    if (text.isEmpty && _pending.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    final repo = ref.read(chatRepositoryProvider);
    final attachments = List<ChatAttachment>.from(_pending);
    final shownText = text.isEmpty
        ? 'Please break down this ${attachments.first.kind == 'pdf' ? 'PDF' : 'image'}.'
        : text;
    try {
      final userMessage = await repo.addMessage(
        sessionId: widget.sessionId,
        role: 'user',
        content: shownText,
        attachments: attachments,
      );
      final newTitle = await repo.getSessionTitle(widget.sessionId);
      if (!mounted) return;
      setState(() {
        _messages.add(userMessage);
        _pending.clear();
        _input.clear();
        _title = newTitle ?? _title;
      });
      _scrollToBottom();

      final profile =
          ref.read(activeProfileProvider).value ?? ProfileType.general;
      final language = ref.read(accessibilityPreferencesProvider).replyLanguage;
      final notesText = _collectNotes(attachments);
      final history = <ChatTurn>[];
      for (final m in _messages) {
        final attachmentText = m.attachments
            .where((a) => a.text.trim().isNotEmpty)
            .map(
              (a) => '[Attached ${a.kind.toUpperCase()}: ${a.name}]\n${a.text}',
            )
            .join('\n\n');
        final content = m.fromUser && attachmentText.isNotEmpty
            ? '${m.content}\n\n$attachmentText'
            : m.content;
        history.add(ChatTurn(role: m.role, content: content));
      }
      final service = await ref.read(aiChatServiceProvider.future);
      final reply = await service.send(
        history: history,
        profile: profile,
        notesText: notesText,
        language: language,
      );
      final assistantMessage = await repo.addMessage(
        sessionId: widget.sessionId,
        role: 'assistant',
        content: reply.text,
        answerSource: reply.source,
      );
      final saved = reply.notice == null
          ? assistantMessage
          : ChatMessage(
              id: assistantMessage.id,
              sessionId: assistantMessage.sessionId,
              role: assistantMessage.role,
              content: '${assistantMessage.content}\n\n---\n_${reply.notice}_',
              attachments: assistantMessage.attachments,
              answerSource: assistantMessage.answerSource,
              createdAt: assistantMessage.createdAt,
            );
      if (!mounted) return;
      setState(() => _messages.add(saved));
      ref.invalidate(chatSessionsProvider);
    } on Object {
      if (!mounted) return;
      setState(
        () => _error =
            'Could not send this message. Check storage and try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollToBottom();
      }
    }
  }

  /// Notes available for the on-device study coach: attachments first, then
  /// the message text when it looks like notes.
  String _collectNotes(List<ChatAttachment> attachments) {
    final attachmentText = attachments
        .map((a) => a.text.trim())
        .where((t) => t.isNotEmpty)
        .join('\n');
    if (attachmentText.isNotEmpty) return attachmentText;
    for (final m in _messages.reversed) {
      if (!m.fromUser) continue;
      final text = m.attachments
          .map((a) => a.text.trim())
          .where((t) => t.isNotEmpty)
          .join('\n');
      if (text.isNotEmpty) return text;
      if (m.content.length > 80) return m.content;
    }
    final last = _messages.isEmpty ? '' : _messages.last.content;
    return last.length > 80 ? last : '';
  }

  Future<void> _pickAttachment() async {
    if (_sending || _attaching) return;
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
                'Add your notes',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            _sheetOption(
              ctx,
              icon: Icons.photo_camera_outlined,
              title: 'Take a photo',
              subtitle: 'Use the camera to capture notes',
              value: 'camera',
            ),
            _sheetOption(
              ctx,
              icon: Icons.image_outlined,
              title: 'Choose an image',
              subtitle: 'Pick a photo from your gallery',
              value: 'gallery',
            ),
            _sheetOption(
              ctx,
              icon: Icons.picture_as_pdf_outlined,
              title: 'Choose a PDF',
              subtitle: 'Pick your notes as a PDF file',
              value: 'pdf',
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    setState(() => _attaching = true);
    try {
      if (choice == 'pdf') {
        await _attachPdf();
      } else {
        await _attachImage(
          choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not read this file. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _attaching = false;
          _attachmentStatus = null;
        });
      }
    }
  }

  Widget _sheetOption(
    BuildContext ctx, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String value,
  }) {
    final scheme = Theme.of(ctx).colorScheme;
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: scheme.primary),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      onTap: () => Navigator.pop(ctx, value),
    );
  }

  Future<void> _attachImage(ImageSource source) async {
    if (mounted) {
      setState(() => _attachmentStatus = 'Reading text from your image…');
    }
    final picked = await ImagePicker().pickImage(
      source: source,
      imageQuality: 88,
      maxWidth: 2000,
    );
    if (picked == null || !mounted) return;
    final text = await const ImageTextOcr().extractFromFile(picked.path);
    if (!mounted) return;
    if (text.trim().isEmpty) {
      setState(() => _attachmentStatus = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No text found in this image. Try a clearer photo with good light.',
          ),
        ),
      );
      return;
    }
    final confirmed = await _confirmAttachment(
      name: picked.name,
      kind: 'image',
      text: text,
    );
    if (confirmed) {
      setState(
        () => _pending.add(
          ChatAttachment(name: picked.name, kind: 'image', text: text),
        ),
      );
    }
  }

  Future<void> _attachPdf() async {
    if (mounted) {
      setState(() => _attachmentStatus = 'Reading your PDF…');
    }
    const pdfGroup = XTypeGroup(
      label: 'PDF',
      extensions: ['pdf'],
      mimeTypes: ['application/pdf'],
      uniformTypeIdentifiers: ['com.adobe.pdf'],
    );
    final file = await openFile(acceptedTypeGroups: [pdfGroup]);
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.isEmpty) {
      setState(() => _attachmentStatus = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not read this PDF. Copy it to the phone and try again.',
          ),
        ),
      );
      return;
    }
    final extracted = const PdfExtractor().extract(bytes);
    if (!mounted) return;
    if (extracted.text.trim().isEmpty) {
      setState(() => _attachmentStatus = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'This PDF has no readable text. It may be scanned images. Take a photo of the pages instead.',
          ),
        ),
      );
      return;
    }
    final confirmed = await _confirmAttachment(
      name: file.name,
      kind: 'pdf',
      text: extracted.text,
    );
    if (confirmed) {
      setState(
        () => _pending.add(
          ChatAttachment(name: file.name, kind: 'pdf', text: extracted.text),
        ),
      );
    }
  }

  Future<bool> _confirmAttachment({
    required String name,
    required String kind,
    required String text,
  }) async {
    final preview = text.length > 900 ? '${text.substring(0, 900)}…' : text;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    kind == 'pdf'
                        ? Icons.picture_as_pdf_outlined
                        : Icons.image_outlined,
                    color: Theme.of(ctx).colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      style: Theme.of(ctx).textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Check that the text is correct.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Flexible(
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 260),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SingleChildScrollView(
                    child: Text(preview, style: const TextStyle(height: 1.5)),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Attach'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return ok == true;
  }

  Future<void> _renameChat() async {
    final repo = ref.read(chatRepositoryProvider);
    final current = await repo.getSessionTitle(widget.sessionId) ?? '';
    if (!mounted) return;
    final controller = TextEditingController(
      text: current == 'New chat' ? '' : current,
    );
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename chat'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'Chat name'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (title != null && title.trim().isNotEmpty) {
      await repo.renameSession(widget.sessionId, title);
      if (mounted) setState(() => _title = title.trim());
      ref.invalidate(chatSessionsProvider);
    }
  }

  Future<void> _deleteChat() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this chat?'),
        content: const Text(
          'All messages in this chat will be removed from this device.',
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
    if (ok != true || !mounted) return;
    await ref.read(chatRepositoryProvider).deleteSession(widget.sessionId);
    ref.invalidate(chatSessionsProvider);
    if (mounted) context.go('/chats');
  }

  Future<void> _newChat() async {
    final profile =
        ref.read(activeProfileProvider).value ?? ProfileType.general;
    final owner = ref.read(dataOwnerProvider);
    final id = await ref
        .read(chatRepositoryProvider)
        .createSession(profile: profile.name, ownerId: owner);
    ref.invalidate(chatSessionsProvider);
    if (mounted) context.pushReplacement('/chat/$id');
  }

  String _cleanReply(String content) =>
      content.replaceAll(RegExp(r'\n+---\n+_.*?_\s*$', dotAll: true), '');

  Future<String?> _saveMaterialSet(
    ParsedStudyMaterial parsed,
    String type,
  ) async {
    Map<String, dynamic>? payload;
    String label = '';
    switch (type) {
      case 'flashcards':
        if (!parsed.hasFlashcards) return null;
        payload = {
          'cards': [for (final card in parsed.flashcards) card.toJson()],
        };
        label = 'Flashcards';
      case 'quiz':
        if (!parsed.hasQuiz) return null;
        payload = {
          'questions': [for (final q in parsed.quiz) q.toJson()],
        };
        label = 'Quiz';
      case 'mindmap':
        final map = parsed.mindMap;
        if (map == null) return null;
        payload = {'map': map.toJson()};
        label = 'Mind map';
      default:
        return null;
    }
    final base = (_title == null || _title == 'New chat')
        ? 'Study notes'
        : _title!;
    final owner = ref.read(dataOwnerProvider);
    final id = await ref
        .read(studyRepositoryProvider)
        .saveStudySet(
          ownerId: owner,
          type: type,
          title: '$base — $label',
          payload: payload,
          source: 'assistant',
        );
    ref.invalidate(studySetsProvider);
    return id;
  }

  Future<void> _openMaterial(ChatMessage message, String type) async {
    final parsed = parseStudyMaterial(_cleanReply(message.content));
    try {
      final id = await _saveMaterialSet(parsed, type);
      if (id == null || !mounted) return;
      await context.push('/library/set/$id');
      ref.invalidate(studySetsProvider);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save this study set. Try again.'),
          ),
        );
      }
    }
  }

  Future<void> _saveAllMaterial(ChatMessage message) async {
    final parsed = parseStudyMaterial(_cleanReply(message.content));
    var saved = 0;
    try {
      for (final type in const ['flashcards', 'quiz', 'mindmap']) {
        final id = await _saveMaterialSet(parsed, type);
        if (id != null) saved++;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved == 0
                ? 'There is no study material to save in this reply.'
                : 'Saved $saved study set(s) to your Study Library.',
          ),
        ),
      );
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save to the library. Try again.'),
          ),
        );
      }
    }
  }

  void _copy(String content) {
    final clean = content.replaceAll(
      RegExp(r'\n+---\n+_.*?_\s*$', dotAll: true),
      '',
    );
    Clipboard.setData(ClipboardData(text: plainTextFromMarkdown(clean)));
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Copied to clipboard')));
  }

  Future<void> _showAttachmentText(ChatAttachment attachment) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(attachment.name, style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 10),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    attachment.text.trim().isEmpty
                        ? 'No text was found in this file.'
                        : attachment.text,
                    style: const TextStyle(height: 1.55),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final profile =
        ref.watch(activeProfileProvider).value ?? ProfileType.general;
    final cloudReady = ref.watch(cloudAiReadyProvider);
    final a11y = ref.watch(accessibilityPreferencesProvider);
    final a11yNotifier = ref.read(accessibilityPreferencesProvider.notifier);
    final modelReady =
        ref.watch(localModelManagerProvider).status.state ==
        LocalModelState.ready;
    final canSend =
        !_sending &&
        !_attaching &&
        !_loading &&
        (_input.text.trim().isNotEmpty || _pending.isNotEmpty);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Row(
          children: [
            const TutorAvatar(size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _title == null || _title == 'New chat' ? 'New chat' : _title!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'AI setup',
            icon: const Icon(Icons.auto_awesome_outlined),
            onPressed: () => showAiSetup(context, ref),
          ),
          IconButton(
            tooltip: a11y.readingRuler
                ? 'Turn off reading ruler'
                : 'Turn on reading ruler',
            icon: Icon(
              a11y.readingRuler
                  ? Icons.horizontal_rule_rounded
                  : Icons.horizontal_rule_outlined,
            ),
            onPressed: () async {
              a11yNotifier.setReadingRuler(!a11y.readingRuler);
              await a11yNotifier.persist();
            },
          ),
          IconButton(
            tooltip: 'New chat',
            icon: const Icon(Icons.edit_square),
            onPressed: _sending ? null : _newChat,
          ),
          PopupMenuButton<String>(
            tooltip: 'Chat options',
            onSelected: (value) {
              if (value == 'rename') _renameChat();
              if (value == 'delete') _deleteChat();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Rename chat')),
              PopupMenuItem(value: 'delete', child: Text('Delete chat')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                if (!cloudReady)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                    child: Material(
                      color: scheme.primary.withValues(alpha: 0.07),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: scheme.outline.withValues(alpha: 0.3),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => showAiSetup(context, ref),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                          child: Row(
                            children: [
                              Icon(
                                Icons.offline_bolt_outlined,
                                size: 18,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  modelReady
                                      ? 'Online AI is off. The offline model is ready and answers in English. The study coach also works.'
                                      : 'Online AI is not set up yet. The rule-based study coach works now. Tap to add the offline model or Gemini.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              TextButton(
                                onPressed: () => showAiSetup(context, ref),
                                child: const Text('Set up'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final rulerTop =
                          (_rulerY ?? constraints.maxHeight / 2) - 26;
                      return Listener(
                        behavior: HitTestBehavior.translucent,
                        onPointerDown: (event) =>
                            setState(() => _rulerY = event.localPosition.dy),
                        onPointerMove: (event) =>
                            setState(() => _rulerY = event.localPosition.dy),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: _loading
                                  ? const Center(
                                      child: CircularProgressIndicator(),
                                    )
                                  : _messages.isEmpty && !_sending
                                  ? _EmptyChat(
                                      profile: profile,
                                      onPrompt: _send,
                                      showSuggestions: !a11y.focusMode,
                                    )
                                  : ListView(
                                      controller: _scroll,
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        12,
                                        12,
                                        8,
                                      ),
                                      children: [
                                        for (final message in _messages)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 16,
                                            ),
                                            child: _MessageView(
                                              message: message,
                                              lineHeight: a11y.lineHeight,
                                              letterSpacing: a11y.letterSpacing,
                                              onOpenAttachment:
                                                  _showAttachmentText,
                                              onCopy: () =>
                                                  _copy(message.content),
                                              onOpenMaterial: (type) =>
                                                  _openMaterial(message, type),
                                              onSaveAll: () =>
                                                  _saveAllMaterial(message),
                                            ),
                                          ),
                                        if (_sending) const _ThinkingBubble(),
                                        if (_error != null)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            child: Text(
                                              _error!,
                                              style: TextStyle(
                                                color: scheme.error,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                            ),
                            if (a11y.readingRuler)
                              Positioned(
                                left: 0,
                                right: 0,
                                top: rulerTop,
                                child: IgnorePointer(
                                  child: Semantics(
                                    label: 'Reading ruler',
                                    child: Container(
                                      height: 52,
                                      decoration: BoxDecoration(
                                        color: scheme.primary.withValues(
                                          alpha: 0.08,
                                        ),
                                        border: Border.symmetric(
                                          horizontal: BorderSide(
                                            color: scheme.primary.withValues(
                                              alpha: 0.55,
                                            ),
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (_messages.isNotEmpty && !_sending && !a11y.focusMode)
                  _QuickActions(onTap: _send),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: scheme.outline.withValues(alpha: 0.45),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: scheme.primary.withValues(alpha: 0.08),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_pending.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  for (final a in _pending)
                                    InputChip(
                                      avatar: Icon(
                                        a.kind == 'pdf'
                                            ? Icons.picture_as_pdf_outlined
                                            : Icons.image_outlined,
                                        size: 18,
                                      ),
                                      label: Text(
                                        a.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      onDeleted: _sending
                                          ? null
                                          : () => setState(
                                              () => _pending.remove(a),
                                            ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        if (_attachmentStatus != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
                            child: Row(
                              children: [
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _attachmentStatus!,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            IconButton(
                              tooltip: 'Add PDF or image',
                              icon: const Icon(Icons.attach_file),
                              onPressed: _sending || _attaching
                                  ? null
                                  : _pickAttachment,
                            ),
                            Expanded(
                              child: TextField(
                                controller: _input,
                                minLines: 1,
                                maxLines: 4,
                                maxLength: 3000,
                                readOnly: _sending,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: InputDecoration(
                                  counterText: '',
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 12,
                                  ),
                                  hintText: _listening
                                      ? 'Listening…'
                                      : 'Message NeuroScript AI…',
                                ),
                                onSubmitted: (_) {
                                  if (canSend) _send();
                                },
                              ),
                            ),
                            Dictation(
                              _input,
                              onActive: (v) => setState(() => _listening = v),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(
                                right: 2,
                                bottom: 2,
                              ),
                              child: IconButton.filled(
                                tooltip: 'Send',
                                constraints: const BoxConstraints.tightFor(
                                  width: 42,
                                  height: 42,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed: canSend ? () => _send() : null,
                                icon: const Icon(Icons.arrow_upward_rounded),
                              ),
                            ),
                          ],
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
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onTap});
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const actions = [
      ('Break down my notes', Icons.lightbulb_outline),
      ('Explain it simply', Icons.chat_bubble_outline),
      ('Make flashcards', Icons.style_outlined),
      ('Quiz me', Icons.quiz_outlined),
    ];
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: actions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (label, icon) = actions[index];
          return ActionChip(
            avatar: Icon(icon, size: 17, color: scheme.primary),
            label: Text(label),
            backgroundColor: scheme.surfaceContainerLow,
            side: BorderSide(color: scheme.outline.withValues(alpha: 0.35)),
            onPressed: () => onTap(label),
          );
        },
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    required this.message,
    required this.lineHeight,
    required this.letterSpacing,
    required this.onOpenAttachment,
    required this.onCopy,
    required this.onOpenMaterial,
    required this.onSaveAll,
  });
  final ChatMessage message;
  final double lineHeight;
  final double letterSpacing;
  final ValueChanged<ChatAttachment> onOpenAttachment;
  final VoidCallback onCopy;
  final ValueChanged<String> onOpenMaterial;
  final VoidCallback onSaveAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (message.fromUser) {
      return ChatBubble(
        fromUser: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (message.attachments.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: [
                  for (final a in message.attachments)
                    ActionChip(
                      avatar: Icon(
                        a.kind == 'pdf'
                            ? Icons.picture_as_pdf_outlined
                            : Icons.image_outlined,
                        size: 18,
                      ),
                      label: Text(a.name, overflow: TextOverflow.ellipsis),
                      onPressed: () => onOpenAttachment(a),
                    ),
                ],
              ),
            if (message.attachments.isNotEmpty) const SizedBox(height: 6),
            Text(message.content, style: theme.textTheme.bodyLarge),
          ],
        ),
      );
    }
    final label = switch (message.answerSource) {
      'gemini' => 'NeuroScript AI · Gemini',
      'edge' => 'NeuroScript AI · Supabase Edge Function',
      'proxy' => 'NeuroScript AI · Server (legacy)',
      'local' => 'NeuroScript AI · On-device model',
      'safety' => 'NeuroScript AI · Safety notice',
      _ => 'NeuroScript AI · On-device coach',
    };
    final clean = message.content.replaceAll(
      RegExp(r'\n+---\n+_.*?_\s*$', dotAll: true),
      '',
    );
    final noticeMatch = RegExp(
      r'\n+---\n+_(.*?)_\s*$',
      dotAll: true,
    ).firstMatch(message.content);
    final scheme = theme.colorScheme;
    final material = parseStudyMaterial(clean);
    return ChatBubble(
      label: label,
      labelIcon: switch (message.answerSource) {
        'offline' || 'local' => Icons.memory,
        'safety' => Icons.shield_outlined,
        _ => Icons.auto_awesome_outlined,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StudyMessageBody(
            clean,
            lineHeight: lineHeight,
            letterSpacing: letterSpacing,
          ),
          if (!material.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (material.hasFlashcards)
                    ActionChip(
                      avatar: Icon(
                        Icons.style_outlined,
                        size: 17,
                        color: scheme.primary,
                      ),
                      label: Text(
                        'Study flashcards (${material.flashcards.length})',
                      ),
                      onPressed: () => onOpenMaterial('flashcards'),
                    ),
                  if (material.hasQuiz)
                    ActionChip(
                      avatar: Icon(
                        Icons.quiz_outlined,
                        size: 17,
                        color: scheme.primary,
                      ),
                      label: Text('Start quiz (${material.quiz.length})'),
                      onPressed: () => onOpenMaterial('quiz'),
                    ),
                  if (material.hasMindMap)
                    ActionChip(
                      avatar: Icon(
                        Icons.account_tree_outlined,
                        size: 17,
                        color: scheme.primary,
                      ),
                      label: const Text('Open mind map'),
                      onPressed: () => onOpenMaterial('mindmap'),
                    ),
                  ActionChip(
                    avatar: Icon(
                      Icons.library_add_outlined,
                      size: 17,
                      color: scheme.primary,
                    ),
                    label: const Text('Save to library'),
                    onPressed: onSaveAll,
                  ),
                ],
              ),
            ),
          if (noticeMatch != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                noticeMatch.group(1)!,
                style: theme.textTheme.bodySmall,
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ReadAloudButton(plainTextFromMarkdown(clean)),
              IconButton(
                tooltip: 'Copy reply',
                icon: const Icon(Icons.copy_rounded, size: 20),
                onPressed: onCopy,
              ),
              const Spacer(),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.35),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThinkingBubble extends StatelessWidget {
  const _ThinkingBubble();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChatBubble(
      label: 'NeuroScript AI',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outline.withValues(alpha: 0.28)),
        ),
        child: const _TypingDots(),
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: 'NeuroScript AI is thinking',
      child: SizedBox(
        height: 16,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Opacity(
                      opacity: _dotOpacity(i),
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  double _dotOpacity(int index) {
    if (MediaQuery.disableAnimationsOf(context)) return 0.6;
    final phase = (_controller.value - index * 0.18) % 1.0;
    final wave = (math.sin(phase * math.pi * 2) + 1) / 2;
    return 0.3 + 0.7 * wave;
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({
    required this.profile,
    required this.onPrompt,
    this.showSuggestions = true,
  });
  final ProfileType profile;
  final ValueChanged<String> onPrompt;
  final bool showSuggestions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const suggestions = <(String, IconData)>[
      ('Break down my notes', Icons.lightbulb_outline),
      ('Explain it simply', Icons.chat_bubble_outline),
      ('Give me small steps', Icons.stairs_outlined),
      ('Make a mind map', Icons.account_tree_outlined),
      ('Make flashcards', Icons.style_outlined),
      ('Quiz me', Icons.quiz_outlined),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, 560.0);
        final cardWidth = (width - 34) / 2;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
          child: Center(
            child: SizedBox(
              width: width,
              child: Column(
                children: [
                  const TutorAvatar(size: 54),
                  const SizedBox(height: 14),
                  Text(
                    'How can I help you study?',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Send your notes as text, a PDF or a photo. I will break them into small, clear parts.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (showSuggestions)
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final (title, icon) in suggestions)
                          SizedBox(
                            width: cardWidth,
                            child: Material(
                              color: scheme.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: scheme.outline.withValues(alpha: 0.35),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => onPrompt(title),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      Icon(
                                        icon,
                                        size: 20,
                                        color: scheme.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          title,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 18),
                  Text(
                    showSuggestions
                        ? 'Tip: tap the paperclip to add a PDF or a photo.'
                        : 'Focus mode is on. Extra prompts are hidden. Tap the paperclip to add notes, or type below.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
