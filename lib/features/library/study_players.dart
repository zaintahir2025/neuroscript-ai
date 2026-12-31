// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/library/study_players.dart
//
// Interactive learning widgets: flashcard player, quiz player and mind map
// view. Content comes only from saved study material. The quiz records the
// learner's own check, not an automated grade.
// ============================================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/study_material_parser.dart';
import '../common/read_aloud.dart';

class FlashcardPlayer extends StatefulWidget {
  const FlashcardPlayer({super.key, required this.items});
  final List<FlashcardItem> items;

  @override
  State<FlashcardPlayer> createState() => _FlashcardPlayerState();
}

class _FlashcardPlayerState extends State<FlashcardPlayer> {
  List<FlashcardItem> _order = [];
  int _index = 0;
  bool _revealed = false;
  final Set<String> _needsReview = {};

  @override
  void initState() {
    super.initState();
    _order = List<FlashcardItem>.from(widget.items);
  }

  void _shuffle() {
    setState(() {
      _order = List<FlashcardItem>.from(widget.items)..shuffle(math.Random());
      _index = 0;
      _revealed = false;
    });
  }

  void _move(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= _order.length) return;
    setState(() {
      _index = next;
      _revealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (_order.isEmpty) {
      return const Center(child: Text('This deck has no cards.'));
    }
    final card = _order[_index];
    final marked = _needsReview.contains(card.question);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Card ${_index + 1} of ${_order.length}',
                style: theme.textTheme.titleMedium,
              ),
            ),
            TextButton.icon(
              onPressed: _shuffle,
              icon: const Icon(Icons.shuffle),
              label: const Text('Shuffle'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: (_index + 1) / _order.length,
          semanticsLabel: 'Flashcard progress',
        ),
        const SizedBox(height: 18),
        Semantics(
          label: 'Flashcard front',
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Question', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Text(card.question, style: theme.textTheme.titleLarge),
                  const SizedBox(height: 14),
                  if (!_revealed) ...[
                    Text(
                      'Think of the answer first, then tap "Show answer".',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => setState(() => _revealed = true),
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text('Show answer'),
                    ),
                  ] else ...[
                    const Divider(height: 24),
                    Semantics(
                      label: 'Flashcard answer',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Answer', style: theme.textTheme.labelLarge),
                          const SizedBox(height: 6),
                          Text(card.answer, style: theme.textTheme.bodyLarge),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        ReadAloudButton(card.question),
                        ReadAloudButton(card.answer),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              if (marked) {
                                _needsReview.remove(card.question);
                              } else {
                                _needsReview.add(card.question);
                              }
                            });
                          },
                          icon: Icon(
                            marked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                          ),
                          label: Text(
                            marked ? 'Marked for later' : 'Review later',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _index == 0 ? null : () => _move(-1),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Previous'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _index >= _order.length - 1 ? null : () => _move(1),
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Next'),
              ),
            ),
          ],
        ),
        if (_needsReview.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            '${_needsReview.length} card(s) marked for later review.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class QuizPlayer extends StatefulWidget {
  const QuizPlayer({super.key, required this.items, this.onFinished});
  final List<QuizQuestion> items;

  /// Called when the learner finishes the quiz with their self-checked score.
  final Future<void> Function(int correct, int total)? onFinished;

  @override
  State<QuizPlayer> createState() => _QuizPlayerState();
}

class _QuizPlayerState extends State<QuizPlayer> {
  final TextEditingController _answer = TextEditingController();
  int _index = 0;
  int _correct = 0;
  bool _checked = false;
  bool _autoMatch = false;
  bool? _selfCorrect;
  bool _finished = false;

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  void _check({required bool revealOnly}) {
    final item = widget.items[_index];
    final given = _answer.text.trim();
    if (!revealOnly && given.isEmpty) return;
    setState(() {
      _checked = true;
      _autoMatch = !revealOnly && answerLooksCorrect(given, item.answer);
    });
  }

  Future<void> _mark(bool correct) async {
    if (_selfCorrect != null) return;
    final total = widget.items.length;
    setState(() {
      _selfCorrect = correct;
      if (correct) _correct += 1;
      final last = _index >= total - 1;
      if (last) _finished = true;
    });
    if (_finished) {
      await widget.onFinished?.call(_correct, total);
    }
  }

  void _next() {
    if (_index >= widget.items.length - 1) return;
    setState(() {
      _index += 1;
      _checked = false;
      _autoMatch = false;
      _selfCorrect = null;
      _answer.clear();
    });
  }

  void _restart() {
    setState(() {
      _index = 0;
      _correct = 0;
      _checked = false;
      _autoMatch = false;
      _selfCorrect = null;
      _finished = false;
      _answer.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (widget.items.isEmpty) {
      return const Center(child: Text('This quiz has no questions.'));
    }
    if (_finished) {
      final total = widget.items.length;
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
        children: [
          Icon(Icons.emoji_events_outlined, size: 56, color: scheme.primary),
          const SizedBox(height: 12),
          Text(
            'Quiz finished',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'You marked $_correct of $total answers correct.',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'This is your own check. It is not an exam grade.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _restart,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      );
    }
    final item = widget.items[_index];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'Question ${_index + 1} of ${widget.items.length}',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: (_index + 1) / widget.items.length,
          semanticsLabel: 'Quiz progress',
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.question, style: theme.textTheme.titleLarge),
                const SizedBox(height: 14),
                if (!_checked) ...[
                  TextField(
                    controller: _answer,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Your answer',
                      hintText: 'Write your answer in your own words',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _check(revealOnly: false),
                        icon: const Icon(Icons.check),
                        label: const Text('Check answer'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _check(revealOnly: true),
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('I am not sure, show answer'),
                      ),
                    ],
                  ),
                ] else ...[
                  if (_selfCorrect == null) ...[
                    Row(
                      children: [
                        Icon(
                          _autoMatch
                              ? Icons.check_circle_outline
                              : Icons.info_outline,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _autoMatch
                                ? 'Your answer looks close to the model answer.'
                                : 'Compare your answer with the model answer.',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scheme.outline.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Model answer', style: theme.textTheme.labelLarge),
                        const SizedBox(height: 4),
                        Text(item.answer, style: theme.textTheme.bodyLarge),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_selfCorrect == null) ...[
                    Text(
                      'Did your answer match?',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _mark(true),
                          icon: const Icon(Icons.thumb_up_outlined),
                          label: const Text('I got it right'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _mark(false),
                          icon: const Icon(Icons.school_outlined),
                          label: const Text('Not yet'),
                        ),
                      ],
                    ),
                  ] else ...[
                    Text(
                      _selfCorrect == true
                          ? 'Marked correct.'
                          : 'Marked for revision.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _next,
                      icon: const Icon(Icons.arrow_forward),
                      label: Text(
                        _index >= widget.items.length - 1
                            ? 'See result'
                            : 'Next question',
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class MindMapView extends StatefulWidget {
  const MindMapView({super.key, required this.root});
  final MindMapNode root;

  @override
  State<MindMapView> createState() => _MindMapViewState();
}

class _MindMapViewState extends State<MindMapView> {
  bool _outline = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final flat = flattenMindMap(widget.root);
    final readable = flat.map((n) => '${'  ' * n.depth}${n.text}').join('\n');
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.account_tree_outlined),
                  label: Text('Map'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.format_list_bulleted),
                  label: Text('Outline'),
                ),
              ],
              selected: {_outline},
              onSelectionChanged: (value) =>
                  setState(() => _outline = value.first),
            ),
            ReadAloudButton(readable),
          ],
        ),
        const SizedBox(height: 14),
        if (_outline)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final node in flat)
                    Padding(
                      padding: EdgeInsets.only(
                        left: node.depth * 18.0,
                        bottom: 8,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            node.depth == 0
                                ? Icons.circle
                                : Icons.subdirectory_arrow_right,
                            size: node.depth == 0 ? 10 : 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              node.text,
                              style: node.depth == 0
                                  ? theme.textTheme.titleMedium
                                  : theme.textTheme.bodyLarge,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 2.5,
                boundaryMargin: const EdgeInsets.all(60),
                child: _MindMapBranch(
                  node: widget.root,
                  depth: 0,
                  isLast: true,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MindMapBranch extends StatelessWidget {
  const _MindMapBranch({
    required this.node,
    required this.depth,
    required this.isLast,
  });

  final MindMapNode node;
  final int depth;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    child() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: depth == 0 ? 'Main topic: ${node.text}' : node.text,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: depth == 0
                  ? scheme.primary
                  : scheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: depth == 0
                    ? scheme.primary
                    : scheme.primary.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              node.text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: depth == 0 ? Colors.white : scheme.onSurface,
                fontWeight: depth == 0 ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        child(),
        if (node.children.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(left: depth == 0 ? 10 : 16, top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < node.children.length; i++)
                  Padding(
                    padding: EdgeInsets.only(left: 10, top: i == 0 ? 4 : 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Icon(
                            Icons.subdirectory_arrow_right,
                            size: 15,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _MindMapBranch(
                            node: node.children[i],
                            depth: depth + 1,
                            isLast: i == node.children.length - 1,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
