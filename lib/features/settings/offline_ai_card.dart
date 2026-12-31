// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/settings/offline_ai_card.dart
//
// Offline AI status and model manager controls. Used in Settings and in the
// initial profile setup so a learner can prepare the model over Wi-Fi before
// the first offline request.
// ============================================================================

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/local_llm.dart';
import '../providers.dart';

class OfflineAiCard extends ConsumerStatefulWidget {
  const OfflineAiCard({super.key});

  @override
  ConsumerState<OfflineAiCard> createState() => _OfflineAiCardState();
}

class _OfflineAiCardState extends ConsumerState<OfflineAiCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final manager = ref.read(localModelManagerProvider);
      if (manager.status.state == LocalModelState.unknown) {
        manager.refresh();
      }
    });
  }

  Future<void> _download() async {
    await ref.read(localModelManagerProvider).startDownload();
  }

  Future<void> _verify() async {
    final manager = ref.read(localModelManagerProvider);
    final ok = await manager.verifyModel();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'The offline model passed its size and checksum check.' : 'The offline model could not be verified. Check the message above.',
        ),
      ),
    );
  }

  Future<void> _remove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Remove the offline model?'),
        content: const Text(
          'This deletes the downloaded model from this device. Chats and settings stay. You can download it again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep model'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(localModelManagerProvider).removeModel();
  }

  Future<void> _import() async {
    const gguf = XTypeGroup(
      label: 'GGUF model',
      extensions: ['gguf'],
      mimeTypes: ['application/octet-stream'],
    );
    final file = await openFile(acceptedTypeGroups: [gguf]);
    if (file == null) return;
    await ref.read(localModelManagerProvider).importFrom(file.path);
  }

  String _mb(int bytes) => (bytes / 1048576).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final manager = ref.watch(localModelManagerProvider);
    final status = manager.status;
    final busy = status.isBusy;
    final canDownload =
        !busy &&
        (status.state == LocalModelState.notInstalled ||
            status.state == LocalModelState.paused ||
            status.state == LocalModelState.error ||
            status.state == LocalModelState.unknown);
    final canImport =
        !busy &&
        status.state != LocalModelState.ready &&
        status.state != LocalModelState.incompatible;

    final (title, icon, color) = switch (status.state) {
      LocalModelState.unknown => (
        'Checking the offline model…',
        Icons.hourglass_empty,
        scheme.onSurfaceVariant,
      ),
      LocalModelState.notInstalled => (
        'Not downloaded',
        Icons.download_outlined,
        scheme.onSurfaceVariant,
      ),
      LocalModelState.downloading => (
        'Downloading',
        Icons.downloading,
        scheme.primary,
      ),
      LocalModelState.paused => (
        'Paused',
        Icons.pause_circle_outline,
        scheme.primary,
      ),
      LocalModelState.verifying => (
        'Verifying',
        Icons.verified_outlined,
        scheme.primary,
      ),
      LocalModelState.ready => (
        'Ready — works offline',
        Icons.offline_bolt_outlined,
        scheme.primary,
      ),
      LocalModelState.incompatible => (
        'Not available on this device',
        Icons.block_outlined,
        scheme.error,
      ),
      LocalModelState.error => (
        'Needs attention',
        Icons.error_outline,
        scheme.error,
      ),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                      if (status.message.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(status.message, style: theme.textTheme.bodyMedium),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Qwen3 0.6B (English). About 397 MB. Wi-Fi is recommended. '
              'It runs on this phone without internet, an account or a server. '
              'The app still works while it downloads.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (status.state == LocalModelState.downloading ||
                status.state == LocalModelState.verifying) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: status.state == LocalModelState.downloading
                    ? status.progress
                    : null,
                semanticsLabel: 'Offline model progress',
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    '${_mb(status.downloadedBytes)} MB of ${_mb(status.totalBytes)} MB',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (status.bytesPerSecond > 0)
                    Text(
                      '${_mb(status.bytesPerSecond.round())} MB/s',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (status.state == LocalModelState.downloading)
                  OutlinedButton.icon(
                    onPressed: manager.pauseDownload,
                    icon: const Icon(Icons.pause),
                    label: const Text('Pause'),
                  ),
                if (canDownload)
                  FilledButton.icon(
                    onPressed: _download,
                    icon: const Icon(Icons.download),
                    label: Text(
                      status.state == LocalModelState.paused
                          ? 'Resume'
                          : status.state == LocalModelState.error
                          ? 'Retry'
                          : 'Download model',
                    ),
                  ),
                if (status.state == LocalModelState.ready) ...[
                  OutlinedButton.icon(
                    onPressed: busy ? null : _verify,
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Verify'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : _remove,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove model'),
                  ),
                ],
                if (canImport)
                  OutlinedButton.icon(
                    onPressed: busy ? null : _import,
                    icon: const Icon(Icons.folder_open_outlined),
                    label: const Text('Import model file'),
                  ),
                if (!busy &&
                    (status.state == LocalModelState.paused ||
                        status.state == LocalModelState.error))
                  TextButton(
                    onPressed: _remove,
                    child: const Text('Remove partial file'),
                  ),
              ],
            ),
            if (status.state == LocalModelState.ready) ...[
              const SizedBox(height: 8),
              Text(
                'Stored in the app’s private storage. It stays after restarts and compatible app updates.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
