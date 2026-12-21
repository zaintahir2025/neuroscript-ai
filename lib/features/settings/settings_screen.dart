// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: lib/features/settings/settings_screen.dart
//
// Description:
//   Learner accessibility preferences, privacy governance, and app settings.
//   Enables profile switching, typography scaling (1.0x - 2.0x) with live preview,
//   sensory reduced-motion toggle, high-contrast toggle, academic project metadata,
//   and atomic zero-retention database wipe.
//
// Key Concepts:
//   - Dynamic Accessibility Overrides: Updates `accessibilityPreferencesProvider`
//     (text scale up to 2.0x, reduced motion, high contrast) in real time.
//   - Cryptographic Zero-Retention Wipe: Deletes all encrypted database rows
//     and purges the 256-bit key through FlutterSecureStorage.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_config.dart';
import '../../core/theme/app_palettes.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/card_tile.dart';
import '../../core/widgets/section_header.dart';
import '../providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _checking = false;
  String? _connectionStatus;

  Future<void> _checkServer() async {
    setState(() => _checking = true);
    String status;
    try {
      final service = await ref.read(proxyServiceProvider.future);
      final health = await service.checkHealth();
      status = health['status'] == 'Healthy' && health['provider'] == 'Gemini'
          ? 'Server reachable. Gemini is configured. No notes were sent.'
          : 'Server reachable. Gemini is unavailable.';
    } on Exception {
      status = 'Server unreachable. Check Wi-Fi and start the laptop server.';
    }
    if (mounted) {
      setState(() {
        _checking = false;
        _connectionStatus = status;
      });
    }
  }

  void _showPrivacyDetailsDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: Colors.green),
            SizedBox(width: 10),
            Flexible(child: Text('Privacy & Cryptography')),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Local storage and network use',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 6),
              Text(
                'Your photos stay on this device. Notes are saved locally. Online lessons ask before sharing text with the server and Google Gemini.',
                style: TextStyle(fontSize: 13),
              ),
              SizedBox(height: 12),
              Text(
                'AES-256 SQLCipher Encryption at Rest',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 6),
              Text(
                'The database uses SQLite3MultipleCiphers in SQLCipher-compatible mode. Its 256-bit key is stored through FlutterSecureStorage. Automated tests check encrypted-file behavior and wrong-key failure; hardware backing on a physical device is NOT TESTED YET.',
                style: TextStyle(fontSize: 13),
              ),
              SizedBox(height: 12),
              Text(
                'Deterministic Document Hashing',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 6),
              Text(
                'Each note transcript is hashed with SHA-256 after normalization to enforce on-device deduplication without cloud roundtrips.',
                style: TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.info_outline),
            SizedBox(width: 10),
            Flexible(child: Text('About NeuroScript AI')),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'NeuroScript AI · $kAppVersion',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 6),
              Text(
                'A learning assistant for students with dyslexia, ADHD, or autism.',
                style: TextStyle(fontSize: 13),
              ),
              SizedBox(height: 12),
              Text(
                'Academic Project Details',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 4),
              Text(
                '• Department of Computer Science, UET Taxila\n• CS-400 Final Year Project (2026–2027)\n• Supervisor: Mr. Awais Mehmood\n• Authors: Zain Tahir (23-CS-115) & Ujala Sahar (23-CS-135)',
                style: TextStyle(fontSize: 13, height: 1.4),
              ),
              SizedBox(height: 12),
              Text(
                'Milestone Status',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 4),
              Text(
                '• Milestone 1: Planning, architecture, and app shell\n• Milestone 2: Encrypted local study, spaced review, and concept maps\n• Milestone 3: Camera/gallery capture, image preprocessing, on-device OCR, transcript review, and saved scans\n• Milestone 4–5: Study assistant, read-aloud, dictation, optional offline passage selection, and Gemini lessons through the proxy.',
                style: TextStyle(fontSize: 13, height: 1.4),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete All Local Data?'),
        content: const Text(
          'This will permanently wipe your encrypted database, all custom lessons, and spaced repetition history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete All',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final db = ref.read(appDatabaseProvider);
      try {
        await db.clearAllData();
      } on Exception {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not finish clearing data. Please retry.'),
            ),
          );
        }
      } finally {
        if (mounted) {
          ref.invalidate(appDatabaseProvider);
          ref.invalidate(accessibilityPreferencesProvider);
          ref.invalidate(activeProfileProvider);
          ref.invalidate(allLessonsProvider);
          ref.invalidate(deletedLessonsProvider);
          ref.invalidate(schedulerMetricsProvider);
          context.go('/splash');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(appConfigProvider).demoEnabled;
    if (_checking) ref.watch(proxyServiceProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final currentProfile =
        ref.watch(activeProfileProvider).value ?? ProfileType.dyslexia;
    final a11y = ref.watch(accessibilityPreferencesProvider);
    final a11yNotifier = ref.read(accessibilityPreferencesProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Settings'),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                // Active Profile Selection
                const SectionHeader(title: 'Learner Accessibility Profile'),
                Card(
                  child: RadioGroup<ProfileType>(
                    groupValue: currentProfile,
                    onChanged: (newProfile) async {
                      if (newProfile != null) {
                        await ref
                            .read(profileRepositoryProvider)
                            .saveProfile(newProfile);
                        ref.invalidate(activeProfileProvider);
                      }
                    },
                    child: Column(
                      children: ProfileType.values.map((p) {
                        return RadioListTile<ProfileType>(
                          value: p,
                          title: Text(
                            p.displayName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            p.description,
                            style: theme.textTheme.bodySmall,
                          ),
                          activeColor: colorScheme.primary,
                        );
                      }).toList(),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Accessibility Fine-Tuning
                const SectionHeader(title: 'Accessibility Fine-Tuning'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Typography Scaling',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${(a11y.textScale * 100).toInt()}%',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Slider(
                          value: a11y.textScale,
                          min: 1.0,
                          max: 2.0,
                          divisions: 10,
                          label: '${(a11y.textScale * 100).toInt()}%',
                          onChangeEnd: (_) => a11yNotifier.persist(),
                          onChanged: (val) {
                            a11yNotifier.setTextScale(val);
                          },
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Aa  Sample text at ${(a11y.textScale * 100).toInt()}% size.',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const Divider(height: 24),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Reduced Motion',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Disables 3D card flips and bouncy animation transitions.',
                            style: TextStyle(fontSize: 12),
                          ),
                          value: a11y.reducedMotion,
                          onChanged: (val) async {
                            a11yNotifier.setReducedMotion(val);
                            await a11yNotifier.persist();
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'High Contrast Outlines',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Increases contrast borders around all cards and buttons.',
                            style: TextStyle(fontSize: 12),
                          ),
                          value: a11y.highContrast,
                          onChanged: (val) async {
                            a11yNotifier.setHighContrast(val);
                            await a11yNotifier.persist();
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Privacy & Database Encryption Info
                const SectionHeader(title: 'Security & Privacy'),
                Card(
                  child: ListTile(
                    title: Text(
                      online ? 'Online lessons' : 'On-device lessons',
                    ),
                    subtitle: Text(
                      online
                          ? (_connectionStatus ??
                                'Check your lesson server without sending notes.')
                          : 'Flashcards and maps use local rules. No server is required.',
                    ),
                    trailing: online
                        ? IconButton(
                            tooltip: 'Check server connection',
                            onPressed: _checking ? null : _checkServer,
                            icon: _checking
                                ? const CircularProgressIndicator()
                                : const Icon(Icons.sync),
                          )
                        : const Icon(Icons.offline_bolt_outlined),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.lock_outline,
                            color: Colors.green,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Encrypted Local Database',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Scans are saved locally. Online generation requires your consent.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: _showPrivacyDetailsDialog,
                          child: const Text('Details'),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Project & About
                const SectionHeader(title: 'Application Information'),
                CardTile(
                  title: 'About NeuroScript AI',
                  subtitle: 'Academic project details, team credits, and architecture documentation.',
                  leading: const Icon(Icons.info_outline),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: _showAboutDialog,
                ),

                const SizedBox(height: 10),

                // Study Analytics Shortcut
                CardTile(
                  title: 'Learning Analytics & Leitner Boxes',
                  subtitle: 'Inspect review streaks, 5-box card distribution, and mastery metrics.',
                  leading: const Icon(Icons.bar_chart_outlined),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () => context.push('/progress'),
                ),

                const SizedBox(height: 24),

                // Clear Data Danger Zone
                AppButton(
                  label: 'Delete All Data & Reset',
                  icon: Icons.delete_forever,
                  isSecondary: true,
                  onPressed: _confirmDeleteAllData,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
