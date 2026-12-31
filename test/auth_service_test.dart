// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: test/auth_service_test.dart
//
// Pure validation checks for auth forms and friendly error mapping.
// Live Supabase sign up/sign in is NOT TESTED in unit tests.
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/services/auth_service.dart';

void main() {
  final auth = AuthService();

  test('email validation accepts normal addresses and rejects bad ones', () {
    expect(auth.validateEmail('student@example.com'), isNull);
    expect(auth.validateEmail(''), isNotNull);
    expect(auth.validateEmail('not-an-email'), isNotNull);
    expect(auth.validateEmail('a@b'), isNotNull);
  });

  test(
    'password validation requires 8+ characters with letters and numbers',
    () {
      expect(auth.validatePassword('abcd1234'), isNull);
      expect(auth.validatePassword('short1'), isNotNull);
      expect(auth.validatePassword('abcdefgh'), isNotNull);
      expect(auth.validatePassword('12345678'), isNotNull);
    },
  );

  test('display name validation trims and limits length', () {
    expect(auth.validateDisplayName('Ayesha'), isNull);
    expect(auth.validateDisplayName('   '), isNotNull);
    expect(auth.validateDisplayName('a' * 61), isNotNull);
  });

  test('friendly errors hide raw internals and explain next steps', () {
    expect(
      AuthService.friendlyError(const AuthUnavailableException()),
      contains('offline'),
    );
    expect(
      AuthService.friendlyError(Exception('SocketException: failed host')),
      contains('internet'),
    );
    expect(
      AuthService.friendlyError(
        Exception('PostgrestException: PGRST202 delete_my_account'),
      ),
      contains('migration'),
    );
  });
}
