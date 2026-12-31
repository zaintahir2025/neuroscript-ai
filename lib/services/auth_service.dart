// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/auth_service.dart
//
// Supabase authentication: email/password registration, sign in, session
// restoration, password recovery, email change and full account deletion.
// The publishable key is public. Privileged actions run through RLS or the
// security-definer delete_my_account() database function.
// ============================================================================

import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  AuthService({SupabaseClient? client}) : _injected = client;

  final SupabaseClient? _injected;

  SupabaseClient? get _client {
    if (_injected != null) return _injected;
    try {
      return Supabase.instance.client;
    } on Object {
      return null;
    }
  }

  /// True when Supabase was initialized (false in plain unit tests).
  static bool get isAvailable {
    try {
      Supabase.instance.client;
      return true;
    } on Object {
      return false;
    }
  }

  User? get currentUser => _client?.auth.currentUser;
  Session? get currentSession => _client?.auth.currentSession;
  Stream<AuthState>? get authStateChanges => _client?.auth.onAuthStateChange;

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final client = _client;
    if (client == null) throw const AuthUnavailableException();
    return client.auth.signUp(
      email: email.trim(),
      password: password,
      data: displayName == null ? null : {'display_name': displayName.trim()},
    );
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client == null) throw const AuthUnavailableException();
    return client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signOut() async {
    final client = _client;
    if (client == null) return;
    await client.auth.signOut();
  }

  Future<void> resetPassword(String email, {String? redirectTo}) async {
    final client = _client;
    if (client == null) throw const AuthUnavailableException();
    await client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: redirectTo,
    );
  }

  /// Changes the signed-in user's email. Supabase sends a confirmation email
  /// when email confirmation is enabled.
  Future<void> updateEmail(String newEmail) async {
    final client = _client;
    if (client == null) throw const AuthUnavailableException();
    await client.auth.updateUser(UserAttributes(email: newEmail.trim()));
  }

  /// Deletes the whole authentication account through a security-definer
  /// function. This removes the auth user and all rows owned by that user
  /// (profiles, notes, study sets, chats, storage objects via cascade).
  Future<void> deleteAccount() async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return;
    await client.rpc<void>('delete_my_account');
    await client.auth.signOut();
  }

  String? validateEmail(String value) {
    final v = value.trim();
    if (v.isEmpty) return 'Enter an email address.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? validatePassword(String value) {
    if (value.length < 8) return 'Use at least 8 characters.';
    if (!RegExp(r'[A-Za-z]').hasMatch(value) ||
        !RegExp(r'\d').hasMatch(value)) {
      return 'Use letters and numbers.';
    }
    return null;
  }

  String? validateDisplayName(String value) {
    final v = value.trim();
    if (v.isEmpty) return 'Enter your name.';
    if (v.length > 60) return 'Use 60 characters or fewer.';
    return null;
  }

  /// Converts a Supabase or network failure into a short, friendly message.
  static String friendlyError(Object error) {
    if (error is AuthUnavailableException) {
      return 'Sign-in is not available right now. You can keep using the app offline.';
    }
    if (error is AuthException) {
      final code = error.code?.toLowerCase() ?? '';
      final message = error.message.toLowerCase();
      if (code == 'invalid_credentials' || message.contains('invalid login')) {
        return 'The email or password is not correct.';
      }
      if (code == 'email_exists' ||
          code == 'user_already_exists' ||
          message.contains('already registered')) {
        return 'An account with this email already exists. Sign in instead.';
      }
      if (code == 'weak_password' || message.contains('password')) {
        return 'Use a longer password with letters and numbers (at least 8 characters).';
      }
      if (code == 'email_not_confirmed' ||
          message.contains('email not confirmed')) {
        return 'Check your email and confirm your address, then sign in.';
      }
      if (code == 'over_request_rate_limit' ||
          message.contains('rate limit') ||
          message.contains('too many')) {
        return 'Too many tries. Wait a minute and try again.';
      }
      if (code == 'validation_failed' || message.contains('invalid')) {
        return 'Check the email address and try again.';
      }
      if (message.contains('network') ||
          message.contains('socket') ||
          message.contains('connection') ||
          message.contains('failed host')) {
        return 'No internet connection. Check your network and try again.';
      }
      return 'Could not complete this request. Check your details and try again.';
    }
    final text = error.toString().toLowerCase();
    if (text.contains('socket') ||
        text.contains('network') ||
        text.contains('host') ||
        text.contains('connection')) {
      return 'No internet connection. Check your network and try again.';
    }
    if (text.contains('pgrst202') ||
        text.contains('delete_my_account') ||
        text.contains('could not find the function')) {
      return 'Account deletion is not set up on the server yet. Ask the administrator to apply the latest database migration.';
    }
    return 'Something went wrong. Please try again.';
  }
}

class AuthUnavailableException implements Exception {
  const AuthUnavailableException();
}
