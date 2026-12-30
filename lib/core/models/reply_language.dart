// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/core/models/reply_language.dart
//
// Reply language choices for the assistant.
// ============================================================================

enum ReplyLanguage {
  english(
    'english',
    'English',
    'Answers in English.',
    'Always reply in English.',
  ),
  romanUrdu(
    'roman_urdu',
    'Roman Urdu',
    'Urdu written with English letters.',
    'Always reply in Roman Urdu. Roman Urdu means Urdu written with English (Latin) letters, for example "Ye notes is baare mein hain". Do not use Urdu script.',
  ),
  urdu(
    'urdu',
    'Urdu',
    'Urdu script (اردو).',
    'Always reply in Urdu using the Urdu script (اردو رسم الخط). Do not use Roman letters.',
  );

  const ReplyLanguage(
    this.code,
    this.label,
    this.description,
    this.instruction,
  );

  final String code;
  final String label;
  final String description;

  /// Instruction added to the AI system prompt.
  final String instruction;

  static ReplyLanguage fromCode(String? value) {
    for (final language in ReplyLanguage.values) {
      if (language.code == value || language.label == value) return language;
    }
    return ReplyLanguage.english;
  }
}
