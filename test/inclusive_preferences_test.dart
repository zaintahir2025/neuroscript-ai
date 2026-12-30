// Tests for the general learning profile and customizable accessibility settings.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/core/models/profile_type.dart';
import 'package:neuro_script/core/models/reply_language.dart';
import 'package:neuro_script/core/theme/app_theme.dart';
import 'package:neuro_script/core/widgets/study_message.dart';
import 'package:neuro_script/features/providers.dart';

void main() {
  test('general learning profile is available without a disability label', () {
    expect(ProfileType.values, contains(ProfileType.general));
    expect(ProfileType.general.displayName, 'General learner');
    expect(ProfileType.general.answerStyle, isNotEmpty);
    expect(ProfileType.fromString('general'), ProfileType.general);
    expect(ProfileType.fromString('unknown'), ProfileType.general);
  });

  test('every profile has a buildable theme, including general', () {
    for (final profile in ProfileType.values) {
      final theme = AppTheme.getTheme(profile);
      expect(theme.useMaterial3, isTrue);
      expect(theme.textTheme.bodyLarge, isNotNull);
    }
  });

  test('accessibility preferences round-trip and clamp values', () {
    const values = AccessibilityPreferences(
      textScale: 1.4,
      lineHeight: 1.8,
      letterSpacing: 0.6,
      reducedMotion: true,
      highContrast: true,
      readingRuler: true,
      focusMode: true,
      replyLanguage: ReplyLanguage.romanUrdu,
    );
    final restored = AccessibilityPreferences.fromJson(values.toJson());
    expect(restored.textScale, 1.4);
    expect(restored.lineHeight, 1.8);
    expect(restored.letterSpacing, 0.6);
    expect(restored.reducedMotion, isTrue);
    expect(restored.highContrast, isTrue);
    expect(restored.readingRuler, isTrue);
    expect(restored.focusMode, isTrue);
    expect(restored.replyLanguage, ReplyLanguage.romanUrdu);

    final clamped = AccessibilityPreferences.fromJson({
      'scale': 9,
      'lineHeight': 0.1,
      'spacing': 99,
      'language': 'urdu',
    });
    expect(clamped.textScale, 2.0);
    expect(clamped.lineHeight, 1.3);
    expect(clamped.letterSpacing, 2.0);
    expect(clamped.replyLanguage, ReplyLanguage.urdu);
  });

  test('old saved settings still load with safe defaults', () {
    final restored = AccessibilityPreferences.fromJson({'scale': 1.2});
    expect(restored.textScale, 1.2);
    expect(restored.lineHeight, 1.55);
    expect(restored.letterSpacing, 0.0);
    expect(restored.readingRuler, isFalse);
    expect(restored.focusMode, isFalse);
  });

  testWidgets('study message applies chosen line and letter spacing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.getTheme(ProfileType.general),
        home: const Scaffold(
          body: StudyMessageBody(
            '## Big picture\nCells are the basic unit of life.',
            lineHeight: 1.9,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
    expect(find.textContaining('basic unit of life'), findsOneWidget);
    final richTexts = tester.widgetList<RichText>(find.byType(RichText));
    expect(richTexts, isNotEmpty);
    final body = richTexts.last;
    expect(body.text.style?.height, 1.9);
    expect(body.text.style?.letterSpacing, 1.2);
  });
}
