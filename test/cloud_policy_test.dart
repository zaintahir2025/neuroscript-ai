// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: test/cloud_policy_test.dart
//
// Regression tests for the Gemini age restriction: release builds (no
// CLOUD_AI_ADULT_EVALUATION define) keep cloud AI off and use on-device AI.
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/core/app_config.dart';

void main() {
  test('release environment keeps cloud AI off', () {
    final config = AppConfig.fromEnvironment();
    expect(config.allowCloudAi, isFalse);
    expect(config.edgeEnabled, isFalse);
    // The Supabase endpoint is still configured for auth and sync.
    expect(config.supabaseUrl, startsWith('https://'));
  });

  test('cloud AI is allowed only when the evaluation flag is set', () {
    const config = AppConfig(allowCloudAi: true);
    expect(config.edgeEnabled, isTrue);
    const off = AppConfig(allowCloudAi: false);
    expect(off.edgeEnabled, isFalse);
  });
}
