// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/offline_study_coach.dart
//
// Rule-based study breakdown that runs on the device. It uses only the
// student's own text and needs no internet or AI model. Its effects on
// learning are NOT MEASURED YET. It supports English, Roman Urdu and Urdu.
// ============================================================================

import '../core/models/profile_type.dart';
import '../core/models/reply_language.dart';

class OfflineStudyCoach {
  const OfflineStudyCoach();

  /// Builds a structured breakdown of [notes] as simple markdown.
  String breakdownNotes({
    required String notes,
    required ProfileType profile,
    String request = '',
    ReplyLanguage language = ReplyLanguage.english,
  }) {
    final lines = _cleanLines(notes);
    if (lines.isEmpty) {
      return offlineGuidance(profile, language: language);
    }
    final t = _Texts.of(language);
    final lower = request.toLowerCase();
    final wantsMap = lower.contains('mind map');
    final wantsCards = lower.contains('flashcard');
    final wantsQuiz = lower.contains('quiz') || lower.contains('test me');
    final wantsPlan = lower.contains('plan');

    final pairs = <({String term, String meaning})>[];
    final ideas = <String>[];
    final steps = <String>[];
    for (final line in lines) {
      final pair = _pairFromLine(line);
      if (pair != null) {
        pairs.add(pair);
        continue;
      }
      final stripped = line.replaceFirst(RegExp(r'^[-*•]\s+'), '').trim();
      if (RegExp(
        r'^(\d+[.)]|first|second|third|next|then|finally|step\s*\d+)',
        caseSensitive: false,
      ).hasMatch(stripped)) {
        steps.add(stripped);
      }
      for (final sentence in _sentences(stripped)) {
        if (sentence.length > 8) ideas.add(sentence);
      }
    }
    final topic = pairs.isNotEmpty
        ? pairs.first.term
        : (ideas.isNotEmpty
              ? _shorten(ideas.first, 60)
              : _shorten(lines.first, 60));
    final b = StringBuffer();

    b.writeln('## ${t.bigPicture}');
    b.writeln(
      t.bigPictureLine(
        topic,
        ideas.isNotEmpty ? _shorten(ideas.first, 140) : lines.first,
      ),
    );

    if (wantsPlan) {
      b.writeln();
      b.writeln('## ${t.yourPlan}');
      for (var i = 0; i < t.planSteps.length; i++) {
        b.writeln('${i + 1}. ${t.planSteps[i]}');
      }
    }

    b.writeln();
    b.writeln('## ${t.keyIdeas}');
    final maxIdeas = profile == ProfileType.adhd ? 5 : 7;
    for (final idea in ideas.take(maxIdeas)) {
      b.writeln('- ${_shorten(idea, 220)}');
    }
    if (ideas.isEmpty) {
      b.writeln('- ${_shorten(lines.first, 220)}');
    }

    if (steps.isNotEmpty) {
      b.writeln();
      b.writeln('## ${t.stepByStep}');
      var n = 1;
      for (final step in steps.take(profile == ProfileType.adhd ? 5 : 8)) {
        b.writeln('$n. ${step.replaceFirst(RegExp(r'^[-*•]\s+'), '')}');
        n++;
      }
    }

    if (pairs.isNotEmpty) {
      b.writeln();
      b.writeln('## ${t.wordHelp}');
      for (final pair in pairs.take(profile == ProfileType.adhd ? 5 : 8)) {
        b.writeln('- **${pair.term}**: ${_shorten(pair.meaning, 160)}');
      }
    }

    if (wantsMap || !wantsCards && !wantsQuiz) {
      b.writeln();
      b.writeln('## ${t.mindMap}');
      b.writeln('- $topic');
      final children = pairs.isNotEmpty
          ? pairs.map((p) => p.term).where((x) => x != topic)
          : ideas.skip(1);
      for (final child in children.take(profile == ProfileType.adhd ? 4 : 6)) {
        b.writeln('  - ${_shorten(child, 60)}');
      }
    }

    if (wantsQuiz || !wantsCards) {
      b.writeln();
      b.writeln('## ${t.checkYourself}');
      var q = 1;
      for (final pair in pairs.take(4)) {
        b.writeln(t.questionAbout(pair.term, q++));
      }
      if (pairs.isEmpty) {
        for (final idea in ideas.take(3)) {
          b.writeln(t.questionAboutIdea(_shorten(idea, 70), q++));
        }
      }
      if (pairs.isNotEmpty || ideas.isNotEmpty) {
        b.writeln();
        b.writeln('**${t.answers}**');
        var a = 1;
        for (final pair in pairs.take(4)) {
          b.writeln('$a. ${_shorten(pair.meaning, 100)}');
          a++;
        }
        if (pairs.isEmpty) {
          for (final idea in ideas.take(3)) {
            b.writeln('$a. ${_shorten(idea, 100)}');
            a++;
          }
        }
      }
    }

    b.writeln();
    b.writeln('## ${t.flashcards}');
    final cards = pairs.isNotEmpty
        ? pairs
        : [
            for (final idea in ideas.take(3))
              (term: _shorten(idea, 50), meaning: idea),
          ];
    for (final card in cards.take(profile == ProfileType.adhd ? 5 : 8)) {
      b.writeln(t.flashcardQuestion(card.term));
      b.writeln(t.flashcardAnswer(_shorten(card.meaning, 160)));
    }

    b.writeln();
    b.writeln('## ${t.examFocus}');
    if (pairs.isNotEmpty) {
      b.writeln(
        '- ${t.examDefine(pairs.take(5).map((p) => p.term).join(', '))}',
      );
    }
    if (ideas.isNotEmpty) {
      b.writeln('- ${t.examExplain(_shorten(ideas.first, 100))}');
    }
    b.writeln('- ${t.examNote}');
    return b.toString().trim();
  }

  /// Honest reply when the device has no notes or no online AI is set up.
  String offlineGuidance(
    ProfileType profile, {
    ReplyLanguage language = ReplyLanguage.english,
  }) => _Texts.of(language).guidance;

  /// Reply when the notes do not answer a question.
  String noAnswer({
    required String question,
    ReplyLanguage language = ReplyLanguage.english,
  }) => _Texts.of(language).noAnswer;

  /// Answers a question from the notes when offline by quoting matching lines.
  String quoteAnswer({
    required String notes,
    required String question,
    ReplyLanguage language = ReplyLanguage.english,
  }) {
    final t = _Texts.of(language);
    final lines = _cleanLines(notes);
    final words = question
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.length > 3)
        .toSet();
    final hits = <String>[];
    for (final line in lines) {
      final lower = line.toLowerCase();
      if (words.any(lower.contains)) hits.add(line);
    }
    if (hits.isEmpty) return '';
    final b = StringBuffer('## ${t.fromYourNotes}\n\n');
    for (final hit in hits.take(4)) {
      b.writeln('- $hit');
    }
    return b.toString().trim();
  }

  List<String> _cleanLines(String text) => text
      .split(RegExp(r'\r\n|\r|\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  ({String term, String meaning})? _pairFromLine(String line) {
    final clean = line.replaceFirst(RegExp(r'^[-*•]\s+'), '').trim();
    for (final sep in [':', ' - ', ' – ', ' = ', ' means ']) {
      final idx = clean.indexOf(sep);
      if (idx > 1 && idx < clean.length - 2) {
        final term = clean.substring(0, idx).trim();
        final meaning = clean.substring(idx + sep.length).trim();
        if (term.length <= 48 &&
            meaning.length > 2 &&
            !term.contains('.') &&
            term.split(' ').length <= 6) {
          return (term: term, meaning: meaning);
        }
      }
    }
    return null;
  }

  List<String> _sentences(String text) => text
      .split(RegExp(r'(?<=[.!?])\s+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  String _shorten(String text, int max) {
    final clean = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.length <= max) return clean;
    return '${clean.substring(0, max)}…';
  }
}

class _Texts {
  const _Texts({
    required this.bigPicture,
    required this.bigPictureLine,
    required this.yourPlan,
    required this.planSteps,
    required this.keyIdeas,
    required this.stepByStep,
    required this.wordHelp,
    required this.mindMap,
    required this.checkYourself,
    required this.answers,
    required this.flashcards,
    required this.examFocus,
    required this.questionAbout,
    required this.questionAboutIdea,
    required this.flashcardQuestion,
    required this.flashcardAnswer,
    required this.examDefine,
    required this.examExplain,
    required this.examNote,
    required this.fromYourNotes,
    required this.guidance,
    required this.noAnswer,
  });

  final String bigPicture;
  final String Function(String topic, String idea) bigPictureLine;
  final String yourPlan;
  final List<String> planSteps;
  final String keyIdeas;
  final String stepByStep;
  final String wordHelp;
  final String mindMap;
  final String checkYourself;
  final String answers;
  final String flashcards;
  final String examFocus;
  final String Function(String term, int number) questionAbout;
  final String Function(String idea, int number) questionAboutIdea;
  final String Function(String term) flashcardQuestion;
  final String Function(String answer) flashcardAnswer;
  final String Function(String terms) examDefine;
  final String Function(String idea) examExplain;
  final String examNote;
  final String fromYourNotes;
  final String guidance;
  final String noAnswer;

  static _Texts of(ReplyLanguage language) {
    switch (language) {
      case ReplyLanguage.romanUrdu:
        return _romanUrdu;
      case ReplyLanguage.urdu:
        return _urdu;
      case ReplyLanguage.english:
        return _english;
    }
  }

  static final _english = _Texts(
    bigPicture: 'Big picture',
    bigPictureLine: (topic, idea) => 'This page is about **$topic**. $idea',
    yourPlan: 'Your plan',
    planSteps: const [
      'Read the key ideas below once. Say each one in your own words.',
      'Cover the answers and try the check yourself questions.',
      'Review the flashcards after 10 minutes, then again tomorrow.',
      'Ask me about any idea that still feels unclear.',
    ],
    keyIdeas: 'Key ideas',
    stepByStep: 'Step by step',
    wordHelp: 'Word help',
    mindMap: 'Mind map',
    checkYourself: 'Check yourself',
    answers: 'Answers',
    flashcards: 'Flashcards',
    examFocus: 'Exam focus',
    questionAbout: (term, n) => '$n. What is **$term**?',
    questionAboutIdea: (idea, n) => '$n. What does this idea mean: "$idea"?',
    flashcardQuestion: (term) => '- **Q:** What is $term?',
    flashcardAnswer: (answer) => '  **A:** $answer',
    examDefine: (terms) => 'Be ready to define: $terms.',
    examExplain: (idea) => 'Be ready to explain: $idea',
    examNote: 'These points come only from your notes. Check them against your class material.',
    fromYourNotes: 'From your notes',
    guidance: '''## Offline study mode

The online AI is not set up in this build, so I use a rule-based study coach on this device.

1. Tap the paperclip button.
2. Choose a PDF or a photo of your notes.
3. Wait for the text to appear.
4. Tap "Break down my notes".

I can still answer questions about your notes by quoting them. For open questions, add your notes as text, a PDF or an image.''',
    noAnswer: '## From your notes\n\nYour notes do not clearly answer that question. Try asking "Break down my notes" or add the page that covers it.',
  );

  static final _romanUrdu = _Texts(
    bigPicture: 'Bari tasveer',
    bigPictureLine: (topic, idea) =>
        'Ye page **$topic** ke baare mein hai. $idea',
    yourPlan: 'Aap ka plan',
    planSteps: const [
      'Neeche diye ahem khayalat ek baar parhein. Har baat apne lafzon mein kahein.',
      'Jawab chhupa kar "Khud ko jaanchein" ke sawal karein.',
      'Flashcards ko 10 minute baad, phir kal dobara dekhein.',
      'Jo baat samajh na aaye uska poochhein.',
    ],
    keyIdeas: 'Ahem khayal',
    stepByStep: 'Qadam ba qadam',
    wordHelp: 'Lafzon ki madad',
    mindMap: 'Dimaghi naqsha',
    checkYourself: 'Khud ko jaanchein',
    answers: 'Jawabat',
    flashcards: 'Flashcards',
    examFocus: 'Imtihan focus',
    questionAbout: (term, n) => '$n. **$term** kya hai?',
    questionAboutIdea: (idea, n) => '$n. Is baat ka matlab kya hai: "$idea"?',
    flashcardQuestion: (term) => '- **Sawal:** $term kya hai?',
    flashcardAnswer: (answer) => '  **Jawab:** $answer',
    examDefine: (terms) => 'In ki tafseel yaad rakhein: $terms.',
    examExplain: (idea) => 'Is baat ko samjha sakein: $idea',
    examNote:
        'Ye baatein sirf aap ke notes se hain. Class material se mila lein.',
    fromYourNotes: 'Aap ke notes se',
    guidance: '''## Offline study mode

Is build mein online AI set nahi hai. Is liye main phone par rule-based study coach use karta hoon.

1. Paperclip dabayein.
2. PDF ya notes ki photo chunein.
3. Text aane ka intezar karein.
4. "Break down my notes" dabayein.

Main aap ke notes ke bare mein sawal ka jawab unhi lines se de sakta hoon. Khule sawal ke liye notes ko text, PDF ya photo mein add karein.''',
    noAnswer: '## Aap ke notes se\n\nAap ke notes se is sawal ka saaf jawab nahi milta. "Break down my notes" poochhein ya wo page add karein jis mein ye baat hai.',
  );

  static final _urdu = _Texts(
    bigPicture: 'بڑی تصویر',
    bigPictureLine: (topic, idea) => 'یہ صفحہ **$topic** کے بارے میں ہے۔ $idea',
    yourPlan: 'آپ کا منصوبہ',
    planSteps: const [
      'نیچے دیے اہم خیالات ایک بار پڑھیں۔ ہر بات اپنے الفاظ میں کہیں۔',
      'جوابات چھپا کر "خود کو جانچیں" کے سوالات کریں۔',
      'فلیش کارڈز دس منٹ بعد، پھر کل دوبارہ دیکھیں۔',
      'جو بات سمجھ نہ آئے اس کے بارے میں پوچھیں۔',
    ],
    keyIdeas: 'اہم خیالات',
    stepByStep: 'قدم بہ قدم',
    wordHelp: 'الفاظ کی مدد',
    mindMap: 'ذہنی نقشہ',
    checkYourself: 'خود کو جانچیں',
    answers: 'جوابات',
    flashcards: 'فلیش کارڈز',
    examFocus: 'امتحان پر توجہ',
    questionAbout: (term, n) => '$n. **$term** کیا ہے؟',
    questionAboutIdea: (idea, n) => '$n. اس بات کا کیا مطلب ہے: "$idea"؟',
    flashcardQuestion: (term) => '- **سوال:** $term کیا ہے؟',
    flashcardAnswer: (answer) => '  **جواب:** $answer',
    examDefine: (terms) => 'ان کی وضاحت یاد رکھیں: $terms۔',
    examExplain: (idea) => 'اس بات کو سمجھا سکیں: $idea',
    examNote: 'یہ باتیں صرف آپ کے نوٹس سے ہیں۔ کلاس کے مواد سے ملائیں۔',
    fromYourNotes: 'آپ کے نوٹس سے',
    guidance: '''## آف لائن اسٹڈی موڈ

اس بلڈ میں آن لائن AI سیٹ نہیں ہے۔ اس لیے میں فون پر رول بیسڈ اسٹڈی کوچ استعمال کرتا ہوں۔

1. پیپر کلپ دبائیں۔
2. PDF یا نوٹس کی تصویر چنیں۔
3. متن آنے کا انتظار کریں۔
4. "Break down my notes" دبائیں۔

میں آپ کے نوٹس کے بارے میں سوال کا جواب انہی سطروں سے دے سکتا ہوں۔ کھلے سوال کے لیے نوٹس کو متن، PDF یا تصویر میں شامل کریں۔''',
    noAnswer: '## آپ کے نوٹس سے\n\nآپ کے نوٹس سے اس سوال کا واضح جواب نہیں ملتا۔ "Break down my notes" پوچھیں یا وہ صفحہ شامل کریں جس میں یہ بات ہے۔',
  );
}
