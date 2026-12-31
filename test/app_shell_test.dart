// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: test/app_shell_test.dart
//
// Checks that primary navigation stays visible at large text sizes.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/core/models/profile_type.dart';
import 'package:neuro_script/core/theme/app_theme.dart';
import 'package:neuro_script/features/common/study_nav.dart';

void main() {
  testWidgets('four primary destinations stay visible at 200% text size', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.getTheme(ProfileType.general),
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: Scaffold(
            bottomNavigationBar: StudyNavBar(index: 0),
            body: SizedBox.shrink(),
          ),
        ),
      ),
    );
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
