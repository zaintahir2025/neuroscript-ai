// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/splash/splash_screen.dart
//
// Startup screen. Opens the encrypted database and routes to onboarding or
// the chat list.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/database/connection/connection.dart';
import '../providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({
    super.key,
    this.minimumDuration = const Duration(milliseconds: 800),
  });
  final Duration minimumDuration;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _failed = false;
  bool _resetting = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final stopwatch = Stopwatch()..start();
    dynamic profile;
    try {
      profile = await ref.read(activeProfileProvider.future);
    } on Object {
      if (mounted) setState(() => _failed = true);
      return;
    }
    final disableAnimations = mounted
        ? MediaQuery.disableAnimationsOf(context)
        : false;
    final remaining = disableAnimations
        ? 0
        : widget.minimumDuration.inMilliseconds - stopwatch.elapsedMilliseconds;
    if (remaining > 0) {
      await Future<void>.delayed(Duration(milliseconds: remaining));
    }
    if (!mounted) return;
    if (profile == null) {
      context.go('/onboarding');
    } else {
      context.go('/chats');
    }
  }

  void _retry() {
    setState(() => _failed = false);
    ref.invalidate(appDatabaseProvider);
    ref.invalidate(accessibilityPreferencesProvider);
    _bootstrap();
  }

  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Erase local chat history?'),
        content: const Text(
          'This permanently deletes your chats and preferences on this device. You cannot undo this.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep my data'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Erase and start over'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _resetting = true);
    try {
      await ref.read(appDatabaseProvider).close();
      await removeEncryptedDatabase();
      await deleteDatabaseEncryptionKey();
      if (mounted) _retry();
    } on Object {
      if (mounted) {
        setState(() => _resetting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not reset storage. Restart the app.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (_failed) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline, size: 48, color: scheme.primary),
                  const SizedBox(height: 16),
                  Text(
                    'Could not open your saved chats',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Unlock your device and try again. If you need your saved chats, keep your data and ask for help before resetting.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _resetting ? null : _retry,
                    child: const Text('Try again'),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _resetting ? null : _confirmReset,
                    child: const Text('Reset local data…'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset(
                    'assets/branding/app_icon_512.png',
                    width: 104,
                    height: 104,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Icon(
                      Icons.psychology_rounded,
                      size: 64,
                      color: scheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'NeuroScript AI',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your chat study helper',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 28),
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
