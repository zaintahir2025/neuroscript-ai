// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/common/ai_setup_sheet.dart
//
// One simple AI setup entry. It explains the current state in plain words and
// gives direct actions for cloud AI or the offline model. It never requires
// technical terms to continue.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../services/local_llm.dart';
import '../providers.dart';

Future<void> showAiSetup(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _AiSetupSheet(),
  );
}

class _AiSetupSheet extends ConsumerWidget {
  const _AiSetupSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final config = ref.watch(appConfigProvider);
    final settings = ref.watch(aiSettingsProvider).value;
    final manager = ref.watch(localModelManagerProvider);
    final status = manager.status;
    final cloudReady = ref.watch(cloudAiReadyProvider);
    final modelReady = status.state == LocalModelState.ready;
    final hasEdge =
        config.edgeEnabled && ref.watch(edgeAccessTokenProvider) != null;
    final hasCloudSetup = hasEdge || (settings?.hasApiKey ?? false);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.auto_awesome, color: scheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('AI setup', style: theme.textTheme.titleLarge),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'You do not need to choose a technical provider. The app picks the best available option and shows where each answer came from.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              _StatusTile(
                icon: cloudReady
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
                title: cloudReady
                    ? 'Online AI is ready'
                    : hasCloudSetup
                    ? 'Online AI is set up but off'
                    : 'Online AI is not set up',
                subtitle: cloudReady
                    ? 'Replies come from Gemini first, then the offline options.'
                    : 'Optional. Needs your own Gemini key or a configured server, and your consent. Mostly for eligible adult or supervised testing.',
              ),
              const SizedBox(height: 8),
              _StatusTile(
                icon: modelReady
                    ? Icons.offline_bolt_outlined
                    : Icons.download_outlined,
                title: switch (status.state) {
                  LocalModelState.ready => 'Offline model is ready',
                  LocalModelState.downloading => 'Offline model is downloading',
                  LocalModelState.verifying => 'Checking the offline model',
                  LocalModelState.paused => 'Offline model download is paused',
                  LocalModelState.incompatible =>
                    'Offline model is not available on this device',
                  _ => 'Offline model is not downloaded',
                },
                subtitle: status.message.isNotEmpty ? status.message : 'Qwen3 0.6B (English), about 397 MB. Works without internet after download. Wi-Fi is recommended.',
              ),
              if (status.state == LocalModelState.downloading) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: status.progress,
                  semanticsLabel: 'Offline model download progress',
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: manager.pauseDownload,
                      child: const Text('Pause'),
                    ),
                    Text(
                      '${(status.downloadedBytes / 1048576).toStringAsFixed(0)} of ${(status.totalBytes / 1048576).toStringAsFixed(0)} MB',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              const _StatusTile(
                icon: Icons.memory,
                title: 'Rule-based study coach is always ready',
                subtitle: 'Works offline with no download and no account. It uses only your notes.',
              ),
              const SizedBox(height: 16),
              if (!cloudReady &&
                  !modelReady &&
                  status.state != LocalModelState.downloading)
                FilledButton.icon(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final ok = await manager.startDownload();
                    if (!ok && context.mounted) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            manager.status.message.isEmpty
                                ? 'Could not start the download.'
                                : manager.status.message,
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.download),
                  label: const Text('Download offline model'),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  context.push('/settings');
                },
                icon: const Icon(Icons.tune),
                label: const Text('Open AI settings'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Skip for now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: scheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
