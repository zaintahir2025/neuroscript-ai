// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/features/common/read_aloud.dart
//
// Reads a reply aloud with the device text-to-speech engine. A short passage
// stays on screen, and long text is split into small parts.
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Splits text into short parts for the platform speech engine.
int passageEnd(String text, int start) {
  final limit = start + 260;
  if (limit >= text.length) return text.length;
  final boundary = text.lastIndexOf(RegExp(r'[.!?\n\u06d4]'), limit - 1);
  if (boundary > start + 70) return boundary + 1;
  final space = text.lastIndexOf(' ', limit - 1);
  if (space > start) return space + 1;
  return limit;
}

class ReadAloudButton extends StatelessWidget {
  const ReadAloudButton(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Read aloud',
    icon: const Icon(Icons.volume_up_outlined),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (_) => ReadAloudSheet(text),
    ),
  );
}

/// Read-aloud dialog with passage highlighting and speed control. Only one
/// reader speaks at a time: a new reader stops the previous one.
class ReadAloudSheet extends StatefulWidget {
  const ReadAloudSheet(this.text, {super.key});
  final String text;

  @override
  State<ReadAloudSheet> createState() => _ReadAloudSheetState();
}

class _ReadAloudSheetState extends State<ReadAloudSheet> {
  static _ReadAloudSheetState? _active;
  final FlutterTts speaker = FlutterTts();
  bool playing = false;
  bool ready = false;
  double speed = 0.85;
  int start = 0;
  int stop = 0;
  String? error;

  @override
  void initState() {
    super.initState();
    _active?._pause();
    _active = this;
    stop = passageEnd(widget.text, 0);
    unawaited(_init());
  }

  Future<void> _init() async {
    try {
      if (await speaker.isLanguageAvailable('en-US') == true) {
        await speaker.setLanguage('en-US');
      }
      speaker.setCompletionHandler(() {
        if (!mounted || !playing) return;
        if (stop < widget.text.length) {
          setState(() {
            start = stop;
            stop = passageEnd(widget.text, start);
          });
          unawaited(_play());
        } else {
          setState(() {
            playing = false;
            start = 0;
            stop = passageEnd(widget.text, 0);
          });
        }
      });
      speaker.setErrorHandler((_) {
        if (mounted) {
          setState(() {
            playing = false;
            error = 'Could not read aloud. Check the speech voice in device settings.';
          });
        }
      });
      if (mounted) setState(() => ready = true);
    } on Object {
      if (mounted) {
        setState(() {
          error = 'Could not read aloud. Check the speech voice in device settings.';
        });
      }
    }
  }

  Future<void> _play() async {
    try {
      await speaker.setSpeechRate(speed * 0.5);
      await speaker.speak(widget.text.substring(start, stop));
    } on Object {
      if (mounted) {
        setState(() {
          playing = false;
          error = 'Could not read aloud. Check the speech voice in device settings.';
        });
      }
    }
  }

  void _pause() {
    playing = false;
    speaker.stop().catchError((_) => 0);
  }

  @override
  void dispose() {
    if (_active == this) _active = null;
    _pause();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      scrollable: true,
      title: const Text('Read aloud'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: widget.text.substring(0, start)),
                TextSpan(
                  text: widget.text.substring(start, stop),
                  style: TextStyle(
                    backgroundColor: colors.primary,
                    color: colors.onPrimary,
                  ),
                ),
                TextSpan(text: widget.text.substring(stop)),
              ],
            ),
            style: const TextStyle(
              fontFamily: 'Atkinson',
              height: 1.65,
              fontSize: 18,
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(error!, style: TextStyle(color: colors.error)),
          ] else ...[
            const SizedBox(height: 8),
            Text('Speed ${speed.toStringAsFixed(2)}x'),
            Slider(
              min: 0.5,
              max: 1.5,
              divisions: 20,
              value: speed,
              label: speed.toStringAsFixed(2),
              onChanged: (value) => setState(() {
                _pause();
                speed = value;
              }),
            ),
          ],
        ],
      ),
      actions: [
        if (error == null)
          TextButton(
            onPressed: !ready
                ? null
                : () {
                    if (playing) {
                      setState(_pause);
                    } else {
                      setState(() => playing = true);
                      unawaited(_play());
                    }
                  },
            child: Text(playing ? 'Pause' : 'Play'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
