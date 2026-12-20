// ============================================================================
// NeuroScript AI: Learning Assistant for Students with Dyslexia, ADHD, and Autism
// File: lib/features/splash/splash_screen.dart
//
// Description:
//   Application startup screen. Loads bundled study units, reads the saved
//   profile, and routes to onboarding or the study library.
//
// Key Concepts:
//   - Non-Blocking Bootstrap: Seeds the encrypted database asynchronously without
//     freezing the Flutter UI thread.
//   - Minimum Duration: Keeps the startup screen visible briefly on fast loads,
//     unless reduced motion is requested.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/database/connection/connection.dart';
import '../providers.dart';

/// Startup splash screen displaying branding while asynchronously initializing
/// bundled seed datasets and determining learner onboarding status.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({
    super.key,
    this.minimumDuration = const Duration(milliseconds: 1000),
    this.onComplete,
  });

  final Duration minimumDuration;
  final void Function(dynamic profile)? onComplete;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _bootstrapApp();
  }

  Future<void> _bootstrapApp() async {
    final stopwatch = Stopwatch()..start();

    // A locked file is not a new learner. Never route past a failed open.
    dynamic profile;
    try {
      await ref.read(seedImporterProvider).importSeedLessons();
      if (!mounted) return;
      profile = await ref.read(activeProfileProvider.future);
    } on Object {
      if (mounted) setState(() => _failed = true);
      return;
    }

    // 3. Keep the splash visible briefly unless reduced motion is requested.
    final disableAnimations = mounted
        ? MediaQuery.disableAnimationsOf(context)
        : false;
    final remainingMs = disableAnimations
        ? 0
        : widget.minimumDuration.inMilliseconds - stopwatch.elapsedMilliseconds;
    if (remainingMs > 0) {
      await Future.delayed(Duration(milliseconds: remainingMs));
    }

    if (!mounted) return;

    if (widget.onComplete != null) {
      widget.onComplete!(profile);
      return;
    }

    // 4. Navigate to appropriate destination
    if (profile == null) {
      context.go('/onboarding');
    } else {
      context.go('/library');
    }
  }

  bool _failed = false;
  bool _resetting = false;

  void _retry() {
    setState(() => _failed = false);
    ref.invalidate(appDatabaseProvider);
    ref.invalidate(accessibilityPreferencesProvider);
    _bootstrapApp();
  }

  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Erase local study data?'),
        content: const Text(
          'This permanently deletes your notes, cards, progress and preferences on this device. You cannot undo this.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep my data'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Erase and start over'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _resetting = true);
    try {
      // SQL cannot be used to reset a database that failed to open.
      await ref.read(appDatabaseProvider).close();
      await removeEncryptedDatabase();
      await deleteDatabaseEncryptionKey();
      if (mounted) _retry();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not reset storage. Please restart the app.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_failed) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 48,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Could not open your study library',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Unlock your device and try again. If you need your saved notes, keep your data and ask for help before resetting.',
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _resetting ? null : _retry,
                    child: const Text('Try again'),
                  ),
                  const SizedBox(height: 12),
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
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colorScheme.primary.withValues(alpha: 0.10),
              theme.scaffoldBackgroundColor,
              theme.scaffoldBackgroundColor,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Spacer(flex: 2),

                  // App Brand Icon
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: colorScheme.primary.withValues(alpha: 0.16),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                      border: Border.all(
                        color: colorScheme.primary.withValues(alpha: 0.2),
                        width: 1.5,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Image.asset(
                        'assets/branding/app_icon_512.png',
                        width: 104,
                        height: 104,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.psychology_rounded,
                          size: 56,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Title
                  Text(
                    'NeuroScript AI',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),

                  // Subtitle
                  Text(
                    'Privacy-Preserving Study Platform\nfor Neurodivergent Learners',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.textTheme.bodyMedium?.color?.withValues(
                        alpha: 0.75,
                      ),
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const Spacer(flex: 2),

                  // Subtle accessible loading indicator
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: colorScheme.outline.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 14,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Initializing secure offline workspace...',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.textTheme.bodySmall?.color?.withValues(
                              alpha: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(flex: 1),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
