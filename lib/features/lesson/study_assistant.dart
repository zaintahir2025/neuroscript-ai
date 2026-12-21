import 'dart:io';

import 'package:flutter/material.dart';

import '../../services/pocket_tutor.dart';
import 'offline_options.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/profile_type.dart';
import '../../data/models/lesson_model.dart';
import '../../data/repositories/repository_interfaces.dart';
import '../../services/proxy_service.dart';
import '../common/dictation.dart';
import '../common/read_aloud.dart';
import '../providers.dart';

typedef _Turn = ({String user, String text, String result, List<int> sources});

class StudyAssistant extends ConsumerStatefulWidget {
  const StudyAssistant({super.key, required this.lesson, required this.items});
  final LessonModel lesson;
  final List<FlashcardReviewItem> items;
  @override
  ConsumerState<StudyAssistant> createState() => _StudyAssistantState();
}

class _StudyAssistantState extends ConsumerState<StudyAssistant> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final turns = <_Turn>[];
  late final lines = (widget.lesson.rawNotes?.trim().isNotEmpty == true
      ? widget.lesson.rawNotes!.split('\n')
      : widget.items
            .map((i) => '${i.card.question} ${i.card.answer}')
            .toList());
  late final queue = [...widget.items]
    ..sort(
      (a, b) => a.progress.nextReviewDate.compareTo(b.progress.nextReviewDate),
    );
  String? style, error;
  String language = 'Auto';
  bool offline = false,
      busy = false,
      consent = false,
      listening = false,
      practice = false,
      reveal = false,
      paused = false;
  int index = 0, again = 0, asked = 0;
  int roundSize = 3;
  String? adjustment;
  bool spacious = false;
  int get count => queue.length.clamp(0, roundSize);

  Widget supportCheck() {
    const options = {
      'Reading felt hard':
          'Use wider spacing and plain words. Tap the speaker to listen.',
      'I lost focus': 'Try one question per round with short steps.',
      'Wording was unclear': 'Use literal explanations and clear step labels.',
      'The pace is right': 'Keep my current supports.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          'What would help next time?',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const Text(
          'Optional. Adjust the next round on this device. You can skip this.',
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final option in options.keys)
              ChoiceChip(
                label: Text(option),
                selected: adjustment == option,
                onSelected: (_) => setState(() => adjustment = option),
              ),
          ],
        ),
        if (adjustment != null)
          Semantics(liveRegion: true, child: Text(options[adjustment]!)),
      ],
    );
  }

  void nextRound() {
    final previous = count;
    queue.addAll(queue.take(previous).toList());
    queue.removeRange(0, previous);
    if (adjustment != null && adjustment != 'The pace is right') {
      roundSize = adjustment == 'I lost focus' ? 1 : 3;
      spacious = adjustment == 'Reading felt hard';
      style = switch (adjustment) {
        'Reading felt hard' => 'Plain words',
        'I lost focus' => 'Small steps',
        _ => 'Literal',
      };
    }
    adjustment = null;
    index = again = 0;
    reset();
  }

  bool get complete => practice && index >= count;
  bool get locked => busy || listening;
  String get support =>
      style ??
      switch (ref.read(activeProfileProvider).value) {
        ProfileType.adhd => 'Small steps',
        ProfileType.autism => 'Literal',
        _ => 'Plain words',
      };
  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void bottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && scroll.hasClients) {
      scroll.jumpTo(scroll.position.maxScrollExtent);
    }
  });
  void reset() {
    turns.clear();
    input.clear();
    error = null;
    reveal = false;
    asked = 0;
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> chooseMode() async {
    final selected = await showDialog<bool>(
      context: context,
      builder: (_) => const OfflineOptions(),
    );
    if (!mounted || selected == null || selected == offline) return;
    setState(() {
      offline = selected;
      consent = false;
      reset();
    });
  }

  Future<bool> allow() async {
    if (consent) return true;
    consent =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            scrollable: true,
            title: const Text('Ask Gemini about this lesson?'),
            content: Text(
              'Your lesson text, question or answer, recent messages, language, explanation style and installation ID go through ${Uri.parse(ref.read(appConfigProvider).proxyBaseUrl).host}. Gemini receives the study text and conversation. Photos and audio stay out of this request. Leave out private details. This permission lasts until you leave this screen.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Stay offline'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Allow and send'),
              ),
            ],
          ),
        ) ??
        false;
    return consent;
  }

  Future<void> send(String action, [String? prompt]) async {
    final message = prompt ?? input.text.trim();
    if (locked || message.isEmpty || message.length > 1000) return;
    FocusScope.of(context).unfocus();
    if ((!offline && !await allow()) || !mounted) return;
    final history = turns.reversed
        .take(3)
        .toList()
        .reversed
        .expand((t) => ['Student: ${t.user}', 'Tutor: ${t.text}'])
        .toList();
    final question = practice ? queue[index].card.question : '';
    setState(() {
      busy = true;
      error = null;
    });
    bottom();
    try {
      final service = offline
          ? null
          : await ref.read(proxyServiceProvider.future);
      if (!mounted) return;
      final reply = service == null
          ? await PocketTutor.ask(lines, message, history)
          : await service.teach(
              lines: lines,
              action: action,
              message: message,
              history: history,
              question: question,
              style: support,
              language: language,
            );
      if (!mounted) return;
      turns.add((
        user: message,
        text: reply.text,
        result: reply.result,
        sources: reply.sources,
      ));
      if (prompt == null) input.clear();
      if (!practice) asked++;
    } on StateError catch (e) {
      error = offline ? e.message : 'Tutor unavailable. Try again.';
    } on RateLimitException {
      error = 'Please take a short break and try again in a minute.';
    } on Object {
      error = offline
          ? 'Offline search unavailable. Try a shorter note or open saved cards.'
          : 'Tutor unavailable. Check Wi-Fi and the laptop connection. You can still practise offline.';
    } finally {
      if (mounted) {
        setState(() => busy = false);
        bottom();
      }
    }
  }

  Future<void> rate(bool ready) async {
    if (locked) return;
    setState(() => busy = true);
    try {
      await ref
          .read(reviewRepositoryProvider)
          .recordCardResult(cardId: queue[index].card.id, wasCorrect: ready);
      if (!mounted) return;
      ref.invalidate(allLessonsProvider);
      ref.invalidate(schedulerMetricsProvider);
      setState(() {
        if (!ready) again++;
        index++;
        reset();
      });
    } on Object {
      if (mounted) error = 'Could not save. Please try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void switchMode() => setState(() {
    practice = !practice;
    reset();
  });
  Widget passage(String text) {
    final rtl = RegExp(r'[\u0600-\u06ff]').hasMatch(text);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SelectableText(
            text,
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(
              fontSize: 18,
              height: spacious ? 1.95 : 1.65,
              letterSpacing: rtl
                  ? 0
                  : spacious
                  ? 1.1
                  : 0.35,
            ),
          ),
        ),
        if (!listening) ReadAloud(text),
      ],
    );
  }

  Widget sources(List<int> ids) => ExpansionTile(
    title: const Text('Check the notes'),
    children: [
      for (final i in ids.toSet())
        if (i > 0 && i <= lines.length)
          Padding(
            padding: const EdgeInsets.all(8),
            child: passage('L$i  ${lines[i - 1]}'),
          ),
    ],
  );
  Widget reply(_Turn t) {
    final colorScheme = Theme.of(context).colorScheme;
    final label = switch (t.result) {
      'correct' => 'Looks right',
      'retry' => 'Try another way',
      'unsupported' => 'Not in these notes',
      _ => offline ? 'Possible match' : 'Study assistant',
    };
    final accent = switch (t.result) {
      'correct' => Colors.green.shade700,
      'retry' || 'unsupported' => colorScheme.secondary,
      _ => colorScheme.primary,
    };
    final icon = switch (t.result) {
      'correct' => Icons.check_circle_outline,
      'retry' => Icons.refresh,
      'unsupported' => Icons.info_outline,
      _ => Icons.auto_awesome_outlined,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 4, 6),
          child: Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.12),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(4),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Text(
                'You · ${t.user}',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 18, color: accent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          label,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                passage(t.text),
                if (t.sources.isNotEmpty) sources(t.sources),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(activeProfileProvider);
    final online = !offline && ref.watch(appConfigProvider).demoEnabled;
    if (online) ref.watch(proxyServiceProvider);
    final theme = Theme.of(context);
    final current = practice && !complete ? queue[index].card : null;
    final showReply =
        current != null &&
        (reveal ||
            turns.any((t) => t.result == 'correct' || t.result == 'retry'));
    if (paused) {
      return Scaffold(
        appBar: AppBar(title: const Text('Study break')),
        body: Center(
          child: FilledButton.icon(
            onPressed: () => setState(() => paused = false),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Resume when ready'),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Study assistant'),
        actions: [
          if (Platform.isAndroid)
            IconButton(
              tooltip: 'Offline study',
              onPressed: locked ? null : chooseMode,
              icon: Icon(
                offline
                    ? Icons.offline_pin
                    : Icons.download_for_offline_outlined,
              ),
            ),
          IconButton(
            tooltip: 'Take a break',
            onPressed: locked ? null : () => setState(() => paused = true),
            icon: const Icon(Icons.pause_circle_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    controller: scroll,
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        widget.lesson.title,
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      if (queue.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: locked ? null : switchMode,
                          icon: Icon(
                            practice
                                ? Icons.forum_outlined
                                : Icons.quiz_outlined,
                          ),
                          label: Text(
                            practice
                                ? 'Ask a question'
                                : complete || index >= count
                                ? 'Practice summary'
                                : 'Practise · ${count - index} ${count - index == 1 ? 'question' : 'questions'} left',
                          ),
                        ),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text('$support · $language'),
                        leading: const Icon(Icons.tune),
                        children: [
                          const Text(
                            'Choose what helps you understand this lesson.',
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final s in [
                                'Plain words',
                                'Small steps',
                                'Literal',
                              ])
                                ChoiceChip(
                                  label: Text(s),
                                  selected: s == support,
                                  onSelected: locked
                                      ? null
                                      : (_) => setState(() => style = s),
                                ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final s in [
                                'Auto',
                                'English',
                                'Roman Urdu',
                                'Urdu',
                              ])
                                ChoiceChip(
                                  label: Text(s),
                                  selected: s == language,
                                  onSelected: locked
                                      ? null
                                      : (_) => setState(() => language = s),
                                ),
                            ],
                          ),
                          const Text(
                            'Language changes new replies. Voice typing uses available device languages.',
                          ),
                        ],
                      ),
                      if (offline)
                        const Text(
                          'On device · Ask for a note passage. Practice uses self-checks.',
                        ),
                      if (!online && !offline)
                        const Text(
                          'Practise and check answers on this device. Tap the download icon for on-device note search.',
                        ),
                      if (online)
                        const Text(
                          'Gemini can make mistakes. Check the notes. Chat clears when you leave or switch activities.',
                        ),
                      if (complete) ...[
                        const SizedBox(height: 24),
                        Text(
                          'Round complete',
                          style: theme.textTheme.headlineSmall,
                        ),
                        Text(
                          'You marked ${count - again} ready and $again to revisit. Your review schedule is updated.',
                        ),
                        supportCheck(),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () => setState(() {
                            nextRound();
                          }),
                          child: const Text('Start another round'),
                        ),
                      ] else if (current != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          support == 'Literal'
                              ? 'Question ${index + 1} of $count. Answer, check, then choose when to review.'
                              : 'Question ${index + 1} of $count · Take your time',
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: (index + 1) / count),
                        const SizedBox(height: 16),
                        passage(current.question),
                        if (!reveal)
                          Wrap(
                            spacing: 8,
                            children: [
                              if (online)
                                TextButton(
                                  onPressed: locked
                                      ? null
                                      : () => send('hint', 'Give me a clue'),
                                  child: const Text('Hint'),
                                ),
                              TextButton(
                                onPressed: locked
                                    ? null
                                    : () => setState(() => reveal = true),
                                child: const Text('Show answer'),
                              ),
                            ],
                          ),
                      ] else if (turns.isEmpty) ...[
                        const SizedBox(height: 16),
                        passage(
                          offline
                              ? 'What are you looking for in your notes?'
                              : online
                              ? 'What would you like to understand? Ask in your own words or choose a starting point.'
                              : 'Read the notes, listen, or practise below.',
                        ),
                        if (online)
                          for (final p in [
                            'Explain the main idea',
                            'Teach me one step at a time',
                            'Help me plan a short revision session',
                          ])
                            OutlinedButton(
                              onPressed: locked ? null : () => send('ask', p),
                              child: Text(p),
                            ),
                        if (lines.isNotEmpty)
                          sources(List.generate(lines.length, (i) => i + 1)),
                      ],
                      for (final t in turns) reply(t),
                      if (online && !practice && turns.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          children: [
                            ActionChip(
                              label: const Text('Simpler words'),
                              onPressed: locked
                                  ? null
                                  : () => send(
                                      'ask',
                                      'Say that again in simpler words.',
                                    ),
                            ),
                            ActionChip(
                              label: const Text('One step at a time'),
                              onPressed: locked
                                  ? null
                                  : () => send(
                                      'ask',
                                      'Break that down into small steps.',
                                    ),
                            ),
                          ],
                        ),
                      if (!practice && asked >= 3 && index < count)
                        FilledButton(
                          onPressed: locked ? null : switchMode,
                          child: const Text(
                            'Ready for a short practice check?',
                          ),
                        ),
                      if (reveal && current != null) ...[
                        const Divider(),
                        passage(current.answer),
                        sources(current.sourceLines),
                      ],
                      if (showReply) ...[
                        const SizedBox(height: 12),
                        const Text('How did that feel? Choose when to review.'),
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: locked ? null : () => rate(false),
                              child: const Text('Revisit sooner'),
                            ),
                            FilledButton(
                              onPressed: locked ? null : () => rate(true),
                              child: const Text('I understand'),
                            ),
                          ],
                        ),
                      ],
                      if (busy)
                        const LinearProgressIndicator(
                          semanticsLabel: 'Working',
                        ),
                      if (error != null)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            error!,
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ),
                    ],
                  ),
                ),
                if (!complete && (online || (offline && !practice)) && !reveal)
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      border: Border(
                        top: BorderSide(
                          color: theme.colorScheme.outline.withValues(
                            alpha: 0.35,
                          ),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: input,
                            minLines: 1,
                            maxLines: 3,
                            maxLength: 1000,
                            readOnly: locked,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: theme
                                  .colorScheme
                                  .surfaceContainerHighest
                                  .withValues(alpha: 0.45),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(
                                  color: theme.colorScheme.outline.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(
                                  color: theme.colorScheme.primary,
                                  width: 2,
                                ),
                              ),
                              counterText: '',
                              hintText: listening
                                  ? 'Listening…'
                                  : practice
                                  ? 'Your answer'
                                  : 'Ask or follow up',
                            ),
                          ),
                        ),
                        if (!busy)
                          Dictation(
                            input,
                            language: language,
                            onActive: (v) => setState(() => listening = v),
                          ),
                        IconButton.filled(
                          tooltip: practice ? 'Check answer' : 'Send question',
                          onPressed: locked
                              ? null
                              : () => send(practice ? 'grade' : 'ask'),
                          icon: const Icon(Icons.send_rounded),
                        ),
                      ],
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
