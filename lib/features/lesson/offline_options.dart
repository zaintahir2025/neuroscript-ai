import 'dart:io';

import 'package:flutter/material.dart';

import '../../services/pocket_tutor.dart';

class OfflineOptions extends StatefulWidget {
  const OfflineOptions({super.key});
  @override
  State<OfflineOptions> createState() => _OfflineOptionsState();
}

class _OfflineOptionsState extends State<OfflineOptions> {
  HttpClient? client;
  bool ready = false, loading = true, partial = false;
  double progress = 0;
  String? error;
  @override
  void initState() {
    super.initState();
    inspect();
  }

  Future<void> inspect() async {
    try {
      final file = await PocketTutor.file;
      ready = await file.exists();
      partial = await File('${file.path}.part').exists();
    } on Object {
      error = 'Could not access device storage.';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> download() async {
    final connection = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    setState(() {
      client = connection;
      error = null;
      progress = 0;
    });
    try {
      await PocketTutor.download(connection, (v) {
        if (mounted) setState(() => progress = v);
      });
    } on StateError catch (e) {
      error = e.message;
    } on Object {
      error = 'Download paused. Resume on Wi-Fi.';
    } finally {
      connection.close(force: true);
      client = null;
      if (mounted) await inspect();
    }
  }

  @override
  void dispose() {
    client?.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Offline study'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Qwen2.5 0.5B · 491 MB\nFind a matching passage in the first 40 lines or 2,400 characters. It may pick the wrong line. Read the source before relying on it.',
        ),
        const SizedBox(height: 12),
        const Text(
          'Use unmetered Wi-Fi. Keep this screen open. No notes are sent to the download site. Voice typing may still use your device’s online speech service.',
        ),
        if (client != null) ...[
          LinearProgressIndicator(value: progress),
          Text('${(progress * 100).floor()}% · Verifying before use'),
        ],
        if (ready) const Text('Model installed'),
        if (error != null) Semantics(liveRegion: true, child: Text(error!)),
        if ((partial || ready) && client == null)
          TextButton(
            onPressed: () async {
              try {
                await PocketTutor.remove();
                if (context.mounted) Navigator.pop(context, false);
              } on Object {
                if (mounted) {
                  setState(() => error = 'Could not delete this file.');
                }
              }
            },
            child: const Text('Delete model files'),
          ),
      ],
    ),
    actions: [
      if (client != null)
        TextButton(
          onPressed: () => client?.close(force: true),
          child: const Text('Pause download'),
        )
      else ...[
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Back to regular mode'),
        ),
        if (!loading)
          FilledButton(
            onPressed: ready ? () => Navigator.pop(context, true) : download,
            child: Text(
              ready
                  ? 'Use offline'
                  : partial
                  ? 'Resume download'
                  : 'Download on Wi-Fi',
            ),
          ),
      ],
    ],
  );
}
