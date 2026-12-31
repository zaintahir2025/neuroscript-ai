// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/main.dart
//
// Entry point. Starts Riverpod, applies the profile-adaptive theme and opens
// the router. Chat history is stored locally in an encrypted database.
// ============================================================================

import 'dart:async' show runZonedGuarded;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/models/profile_type.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/providers.dart';

Future<void> main() async {
  await runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      await Supabase.initialize(
        url: 'https://tzkcgkdfykhhwvenfemc.supabase.co',
        publishableKey: 'sb_publishable_loG_BOlHDqGNVu5h7esccw_wI13GJR8',
      );
      FlutterError.onError = (details) {
        FlutterError.presentError(details);
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        debugPrint('Unhandled app error: ${error.runtimeType}');
        return true;
      };
      ErrorWidget.builder = (_) => const _FriendlyError();
      // The on-device model is never downloaded silently. The learner starts
      // the download in initial setup or in Settings > Offline AI.
      runApp(const ProviderScope(child: NeuroScriptApp()));
    },
    (error, stack) {
      debugPrint('Unhandled zone error: ${error.runtimeType}');
    },
  );
}

class _FriendlyError extends StatelessWidget {
  const _FriendlyError();

  @override
  Widget build(BuildContext context) {
    return const Material(
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Something went wrong on this screen. Go back and try again.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class NeuroScriptApp extends ConsumerWidget {
  const NeuroScriptApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final profileAsync = ref.watch(activeProfileProvider);
    final a11y = ref.watch(accessibilityPreferencesProvider);
    final currentProfile = profileAsync.value ?? ProfileType.general;
    final theme = AppTheme.getTheme(
      currentProfile,
      highContrast: a11y.highContrast,
    );

    return MaterialApp.router(
      title: 'NeuroScript AI',
      debugShowCheckedModeBanner: false,
      theme: theme,
      routerConfig: router,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(minScaleFactor: a11y.textScale),
            disableAnimations: a11y.reducedMotion || media.disableAnimations,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
