// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/core/models/profile_type.dart
//
// Optional presentation presets. These are study preferences, not diagnoses.
// ============================================================================

enum ProfileType {
  general,
  adhd,
  dyslexia,
  autism;

  String get displayName {
    switch (this) {
      case ProfileType.general:
        return 'General learner';
      case ProfileType.adhd:
        return 'ADHD';
      case ProfileType.dyslexia:
        return 'Dyslexia';
      case ProfileType.autism:
        return 'Autism';
    }
  }

  String get description {
    switch (this) {
      case ProfileType.general:
        return 'Neutral colors, balanced text and clear structure for any subject.';
      case ProfileType.adhd:
        return 'Short chunks, one idea per line, clear next steps.';
      case ProfileType.dyslexia:
        return 'Warm colors, wider text spacing, simpler words.';
      case ProfileType.autism:
        return 'Muted colors, literal wording, clear structure.';
    }
  }

  /// Explanation style sent to the assistant.
  String get answerStyle {
    switch (this) {
      case ProfileType.general:
        return 'Use clear, short sentences and common words. Explain hard words. Adjust the amount of detail to the student\'s request. Leave clear space between lines.';
      case ProfileType.adhd:
        return 'Give very short chunks. Use one idea per line. Keep each section to 3 to 5 points. End with one small next step.';
      case ProfileType.dyslexia:
        return 'Use short sentences and simple, common words. Explain hard words. Leave clear space between lines.';
      case ProfileType.autism:
        return 'Use literal language. Do not use idioms or metaphors. State cause and effect clearly.';
    }
  }

  static ProfileType fromString(String val) {
    switch (val.toLowerCase()) {
      case 'general':
        return ProfileType.general;
      case 'adhd':
        return ProfileType.adhd;
      case 'autism':
        return ProfileType.autism;
      case 'dyslexia':
        return ProfileType.dyslexia;
      default:
        return ProfileType.general;
    }
  }
}
