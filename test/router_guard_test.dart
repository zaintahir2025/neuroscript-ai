// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: test/router_guard_test.dart
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/core/models/profile_type.dart';
import 'package:neuro_script/core/routing/app_router.dart';

void main() {
  group('Route guard', () {
    test('does not redirect while loading', () {
      expect(
        evaluateAppRouteGuard(
          isLoading: true,
          profile: null,
          matchedLocation: '/chats',
        ),
        isNull,
      );
    });

    test('splash never redirects', () {
      expect(
        evaluateAppRouteGuard(
          isLoading: false,
          profile: null,
          matchedLocation: '/splash',
        ),
        isNull,
      );
    });

    test('first-time user goes to onboarding', () {
      expect(
        evaluateAppRouteGuard(
          isLoading: false,
          profile: null,
          matchedLocation: '/chats',
        ),
        '/onboarding',
      );
      expect(
        evaluateAppRouteGuard(
          isLoading: false,
          profile: null,
          matchedLocation: '/onboarding',
        ),
        isNull,
      );
    });

    test('user with a profile skips onboarding', () {
      for (final profile in ProfileType.values) {
        expect(
          evaluateAppRouteGuard(
            isLoading: false,
            profile: profile,
            matchedLocation: '/onboarding',
          ),
          '/chats',
        );
        expect(
          evaluateAppRouteGuard(
            isLoading: false,
            profile: profile,
            matchedLocation: '/chats',
          ),
          isNull,
        );
        expect(
          evaluateAppRouteGuard(
            isLoading: false,
            profile: profile,
            matchedLocation: '/chat/abc',
          ),
          isNull,
        );
      }
    });
  });
}
