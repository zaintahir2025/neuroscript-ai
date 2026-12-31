// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/study_material_parser.dart
//
// Turns an assistant reply (markdown sections) into structured study material:
// flashcards, quiz questions and a mind map tree. Parsing is deterministic and
// only uses text that is already in the reply. It never adds facts.
// ============================================================================

class FlashcardItem {
  const FlashcardItem({required this.question, required this.answer});
  final String question;
  final String answer;

  Map<String, dynamic> toJson() => {'q': question, 'a': answer};

  factory FlashcardItem.fromJson(Map<String, dynamic> json) => FlashcardItem(
    question: json['q'] as String? ?? '',
    answer: json['a'] as String? ?? '',
  );
}

class QuizQuestion {
  const QuizQuestion({required this.question, required this.answer});
  final String question;
  final String answer;

  Map<String, dynamic> toJson() => {'q': question, 'a': answer};

  factory QuizQuestion.fromJson(Map<String, dynamic> json) => QuizQuestion(
    question: json['q'] as String? ?? '',
    answer: json['a'] as String? ?? '',
  );
}

class MindMapNode {
  MindMapNode(this.text, [List<MindMapNode>? children])
    : children = children ?? [];
  final String text;
  final List<MindMapNode> children;

  Map<String, dynamic> toJson() => {
    'text': text,
    'children': [for (final child in children) child.toJson()],
  };

  factory MindMapNode.fromJson(Map<String, dynamic> json) =>
      MindMapNode(json['text'] as String? ?? '', [
        for (final child in (json['children'] as List? ?? const []))
          if (child is Map<String, dynamic>) MindMapNode.fromJson(child),
      ]);
}

class ParsedStudyMaterial {
  const ParsedStudyMaterial({
    this.flashcards = const [],
    this.quiz = const [],
    this.mindMap,
  });

  final List<FlashcardItem> flashcards;
  final List<QuizQuestion> quiz;
  final MindMapNode? mindMap;

  bool get hasFlashcards => flashcards.isNotEmpty;
  bool get hasQuiz => quiz.isNotEmpty;
  bool get hasMindMap => mindMap != null;
  bool get isEmpty => !hasFlashcards && !hasQuiz && !hasMindMap;
}

/// Parses markdown reply sections into study material.
ParsedStudyMaterial parseStudyMaterial(String markdown) {
  final sections = <String, List<String>>{};
  String? current;
  for (final raw in markdown.replaceAll('\r\n', '\n').split('\n')) {
    final line = raw.trimRight();
    final trimmed = line.trim();
    if (trimmed.startsWith('## ')) {
      current = trimmed.substring(3).trim().toLowerCase();
      sections.putIfAbsent(current, () => []);
      continue;
    }
    if (current != null) sections[current]!.add(line);
  }

  List<String> linesFor(bool Function(String title) match) {
    final out = <String>[];
    for (final entry in sections.entries) {
      if (match(entry.key)) out.addAll(entry.value);
    }
    return out;
  }

  final cards = _parseFlashcards(
    linesFor(
      (t) =>
          t.contains('flashcard') || t.contains('فلیش') || t.contains('کارڈ'),
    ),
  );
  final quiz = _parseQuiz(
    linesFor(
      (t) =>
          t.contains('check yourself') ||
          t.contains('khud ko jaanch') ||
          t.contains('جانچیں') ||
          t.contains('quiz') ||
          t.contains('سوالات'),
    ),
  );
  final map = _parseMindMap(
    linesFor(
      (t) =>
          t.contains('mind map') ||
          t.contains('dimaghi naqsha') ||
          t.contains('ذہنی نقشہ') ||
          t.contains('map'),
    ),
  );
  return ParsedStudyMaterial(flashcards: cards, quiz: quiz, mindMap: map);
}

String _clean(String value) =>
    value.replaceAll('**', '').replaceAll(RegExp(r'\s+'), ' ').trim();

String _clip(String value, int max) =>
    value.length <= max ? value : '${value.substring(0, max)}…';

String? _afterLabel(String line, List<String> labels) {
  final clean = line.replaceFirst(RegExp(r'^[-*•]\s+'), '').trim();
  for (final label in labels) {
    final pattern = RegExp(
      '^\\*{0,2}${RegExp.escape(label)}\\*{0,2}\\s*[:：]\\s*(.+)\$',
      caseSensitive: false,
    );
    final match = pattern.firstMatch(clean);
    if (match != null) return _clean(match.group(1)!);
  }
  return null;
}

List<FlashcardItem> _parseFlashcards(List<String> lines) {
  final qLabels = ['Q', 'Question', 'Sawal', 'سوال'];
  final aLabels = ['A', 'Answer', 'Jawab', 'جواب'];
  final cards = <FlashcardItem>[];
  final seen = <String>{};
  String? question;
  for (final raw in lines) {
    final questionMatch = _afterLabel(raw, qLabels);
    if (questionMatch != null) {
      question = questionMatch;
      continue;
    }
    final answerMatch = _afterLabel(raw, aLabels);
    if (answerMatch != null && question != null) {
      final q = _clip(question, 300);
      final a = _clip(answerMatch, 700);
      final key = q.toLowerCase();
      if (q.length >= 3 && a.isNotEmpty && seen.add(key)) {
        cards.add(FlashcardItem(question: q, answer: a));
      }
      question = null;
      if (cards.length >= 30) break;
    }
  }
  return cards;
}

List<QuizQuestion> _parseQuiz(List<String> lines) {
  final questions = <String>[];
  final answers = <String>[];
  var inAnswers = false;
  for (final raw in lines) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    final plain = _clean(trimmed);
    if (RegExp(
      r'^(answers|jawabat|جوابات)\s*[:：]?$',
      caseSensitive: false,
    ).hasMatch(plain)) {
      inAnswers = true;
      continue;
    }
    final numbered = RegExp(r'^(\d+)[.)]\s+(.+)$').firstMatch(plain);
    if (numbered == null) {
      if (inAnswers && answers.isNotEmpty) break;
      continue;
    }
    final text = _clip(_clean(numbered.group(2)!), 500);
    if (inAnswers) {
      answers.add(text);
    } else {
      questions.add(text);
    }
  }
  final list = <QuizQuestion>[];
  final seen = <String>{};
  final count = questions.length < answers.length
      ? questions.length
      : answers.length;
  for (var i = 0; i < count; i++) {
    final q = questions[i];
    final a = answers[i];
    if (q.length < 3 || a.isEmpty) continue;
    if (!seen.add(q.toLowerCase())) continue;
    list.add(QuizQuestion(question: q, answer: a));
  }
  return list;
}

MindMapNode? _parseMindMap(List<String> lines) {
  final roots = <MindMapNode>[];
  final stack = <({int depth, MindMapNode node})>[];
  for (final raw in lines) {
    final trimmed = raw.trimRight();
    final trimmedLeft = trimmed.trimLeft();
    if (trimmedLeft.isEmpty) continue;
    final match = RegExp(r'^[-*•]\s+(.*)$').firstMatch(trimmedLeft);
    if (match == null) continue;
    final indent = trimmed.length - trimmedLeft.length;
    final depth = indent ~/ 2;
    final text = _clip(_clean(match.group(1)!), 140);
    if (text.isEmpty) continue;
    final node = MindMapNode(text);
    while (stack.isNotEmpty && stack.last.depth >= depth) {
      stack.removeLast();
    }
    if (stack.isEmpty) {
      if (roots.isEmpty) {
        roots.add(node);
        stack.add((depth: depth, node: node));
      }
      // Extra top-level bullets are ignored once a root exists.
    } else {
      stack.last.node.children.add(node);
      stack.add((depth: depth, node: node));
    }
  }
  if (roots.isEmpty) return null;
  return roots.first;
}

/// Flattens a mind map into a linear outline for screen readers and text view.
List<({int depth, String text})> flattenMindMap(MindMapNode root) {
  final out = <({int depth, String text})>[];
  void visit(MindMapNode node, int depth) {
    out.add((depth: depth, text: node.text));
    for (final child in node.children) {
      visit(child, depth + 1);
    }
  }

  visit(root, 0);
  return out;
}

/// Simple, honest self-check used by the short-answer quiz. It compares word
/// overlap with the stored answer; it is not an automated grade.
bool answerLooksCorrect(String given, String expected) {
  String normalise(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final g = normalise(given);
  final e = normalise(expected);
  if (g.isEmpty || e.isEmpty) return false;
  if (g == e) return true;
  if (g.length >= 4 && e.contains(g)) return true;
  final expectedWords = e.split(' ').where((w) => w.length > 2).toSet();
  if (expectedWords.isEmpty) return g == e;
  final givenWords = g.split(' ').where((w) => w.length > 1).toSet();
  final overlap = expectedWords.where(givenWords.contains).length;
  return overlap / expectedWords.length >= 0.5;
}
