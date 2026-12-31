// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/auth/login_screen.dart
//
// Accessible sign in and sign up screens. Guest use stays available. Errors
// are shown in simple words. Raw passwords are never stored by the app.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../services/auth_service.dart';
import '../providers.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = ref.read(authServiceProvider);
    setState(() => _error = null);
    final emailErr = auth.validateEmail(_email.text);
    final passErr = auth.validatePassword(_password.text);
    if (emailErr != null || passErr != null) {
      setState(() => _error = emailErr ?? passErr);
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await auth.signIn(
        email: _email.text,
        password: _password.text,
      );
      final user = result.user;
      if (user != null) {
        final repo = ref.read(profileRepositoryProvider);
        final existing = await repo.getAccountProfile(user.id);
        if (existing.email.isEmpty) {
          await repo.saveAccountProfile(
            existing.copyWith(
              email: user.email ?? _email.text.trim(),
              displayName:
                  user.userMetadata?['display_name'] as String? ??
                  existing.displayName,
            ),
          );
        }
        try {
          await ref.read(syncServiceProvider).syncAll(user.id);
          await ref
              .read(accessibilityPreferencesProvider.notifier)
              .reloadFromStorage();
        } on Object {
          // Offline sign-in still works; sync can be retried in Profile.
        }
      }
      ref.invalidate(accountProfileProvider);
      ref.invalidate(currentUserIdProvider);
      ref.invalidate(chatSessionsProvider);
      ref.invalidate(notesProvider);
      ref.invalidate(studySetsProvider);
      if (!mounted) return;
      context.go('/home');
    } on Object catch (error) {
      if (mounted) setState(() => _error = AuthService.friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final auth = ref.read(authServiceProvider);
    final err = auth.validateEmail(_email.text);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await auth.resetPassword(_email.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'If this email has an account, a reset link was sent. Check your inbox.',
          ),
        ),
      );
    } on Object catch (error) {
      if (mounted) setState(() => _error = AuthService.friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: AppTheme.headerGradient(scheme),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Image.asset(
                            'assets/branding/app_icon_512.png',
                            width: 64,
                            height: 64,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.psychology,
                              size: 44,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Welcome back',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Sign in to sync your learning data.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.92),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: _obscure,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) {
                      if (!_busy) _submit();
                    },
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(
                        tooltip: _obscure ? 'Show password' : 'Hide password',
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy ? null : _forgot,
                      child: const Text('Forgot password?'),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 4),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: scheme.onErrorContainer,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  color: scheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Sign in'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _busy ? null : () => context.push('/signup'),
                    child: const Text('Create an account'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy ? null : () => context.go('/home'),
                    child: const Text('Continue without an account'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final auth = ref.read(authServiceProvider);
    setState(() {
      _error = null;
      _info = null;
    });
    final nameErr = auth.validateDisplayName(_name.text);
    final emailErr = auth.validateEmail(_email.text);
    final passErr = auth.validatePassword(_password.text);
    String? error;
    if (nameErr != null) {
      error = nameErr;
    } else if (emailErr != null) {
      error = emailErr;
    } else if (passErr != null) {
      error = passErr;
    } else if (_password.text != _confirm.text) {
      error = 'Passwords do not match.';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await auth.signUp(
        email: _email.text,
        password: _password.text,
        displayName: _name.text.trim(),
      );
      final user = result.user;
      final session = result.session;
      if (user != null) {
        await ref
            .read(profileRepositoryProvider)
            .saveAccountProfile(
              (await ref
                      .read(profileRepositoryProvider)
                      .getAccountProfile(user.id))
                  .copyWith(
                    displayName: _name.text.trim(),
                    email: _email.text.trim(),
                  ),
            );
      }
      if (session == null) {
        if (!mounted) return;
        setState(() {
          _info = 'Account created. Check your email to confirm your address, then sign in.';
          _busy = false;
        });
        return;
      }
      if (user != null) {
        try {
          await ref.read(syncServiceProvider).syncAll(user.id);
          await ref
              .read(accessibilityPreferencesProvider.notifier)
              .reloadFromStorage();
        } on Object {
          // Cloud sync can be retried later in Profile.
        }
      }
      ref.invalidate(accountProfileProvider);
      ref.invalidate(currentUserIdProvider);
      ref.invalidate(chatSessionsProvider);
      ref.invalidate(notesProvider);
      ref.invalidate(studySetsProvider);
      if (!mounted) return;
      context.go('/home');
    } on Object catch (error) {
      if (mounted) setState(() => _error = AuthService.friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('A short sign up', style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    'You can add subjects and learning preferences later in Profile. You can also keep using the app without an account.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 60,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: _obscure,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      helperText:
                          'At least 8 characters, with letters and numbers.',
                      suffixIcon: IconButton(
                        tooltip: _obscure ? 'Show password' : 'Hide password',
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirm,
                    obscureText: _obscure,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) {
                      if (!_busy) _submit();
                    },
                    decoration: const InputDecoration(
                      labelText: 'Confirm password',
                    ),
                  ),
                  if (_error != null || _info != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _error != null
                              ? scheme.errorContainer
                              : scheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _error ?? _info!,
                          style: TextStyle(
                            color: _error != null
                                ? scheme.onErrorContainer
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Create account'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy ? null : () => context.go('/home'),
                    child: const Text('Continue without an account'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
