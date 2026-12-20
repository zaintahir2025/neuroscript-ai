// ============================================================================
// NeuroScript AI: Learning Assistant for Students with Dyslexia, ADHD, and Autism
// File: lib/core/models/profile_type.dart
//
// Description:
//   Core domain model for the three profile presets in the initial project scope.
//   Decoupled from presentation and UI theme tokens so data and service layers
//   can utilize profile logic without importing Flutter theme packages.
//
// Key Concepts:
//   - Clean Architecture / Layer Isolation: Keeps domain enums independent of
//     Flutter UI widgets, enabling pure-Dart unit testing and repository sharing.
//   - Profile Defaults: Maps a preset to a display name, description, and review
//     queue default. Presets are not assessments of individual student needs.
// ============================================================================

/// Optional presentation presets for the initial target groups.
enum ProfileType {
  /// Uses the ADHD presentation preset.
  adhd,

  /// Uses the dyslexia presentation preset.
  dyslexia,

  /// Uses the autism presentation preset.
  autism;

  /// Returns the human-readable display name of the profile.
  String get displayName {
    switch (this) {
      case ProfileType.adhd:
        return 'ADHD';
      case ProfileType.dyslexia:
        return 'Dyslexia';
      case ProfileType.autism:
        return 'Autism';
    }
  }

  /// Returns a concise description of the preset's implemented settings.
  String get description {
    switch (this) {
      case ProfileType.adhd:
        return 'Indigo and ochre colors with a five-card default review limit.';
      case ProfileType.dyslexia:
        return 'Warm background with adjusted theme typography.';
      case ProfileType.autism:
        return 'Muted teal color preset.';
    }
  }

  /// Parses a string into a [ProfileType], defaulting to [ProfileType.dyslexia].
  static ProfileType fromString(String val) {
    switch (val.toLowerCase()) {
      case 'adhd':
        return ProfileType.adhd;
      case 'dyslexia':
        return ProfileType.dyslexia;
      case 'autism':
        return ProfileType.autism;
      default:
        return ProfileType.dyslexia;
    }
  }
}
