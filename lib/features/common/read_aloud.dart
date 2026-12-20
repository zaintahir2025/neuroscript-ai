import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

// Keep a short passage on screen and avoid platform utterance length limits.
int passageEnd(String text, int start) {
  final limit = start + 260;
  if (limit >= text.length) return text.length;
  final boundary = text.lastIndexOf(RegExp(r'[.!?\n\u06d4]'), limit - 1);
  if (boundary > start + 70) return boundary + 1;
  final space = text.lastIndexOf(' ', limit - 1);
  if (space > start) return space + 1;
  return (text.codeUnitAt(limit - 1) & 0xfc00) == 0xd800 ? limit - 1 : limit;
}

class ReadAloud extends StatelessWidget {
  const ReadAloud(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Read aloud',
    icon: const Icon(Icons.volume_up_outlined),
    onPressed: () =>
        showDialog<void>(context: context, builder: (_) => _Reader(text)),
  );
}

class _Reader extends StatefulWidget {
  const _Reader(this.text);
  final String text;
  @override
  State<_Reader> createState() => _ReaderState();
}

class _ReaderState extends State<_Reader> with WidgetsBindingObserver {
  final speaker = FlutterTts();
  double speed = 0.85;
  bool playing = false;
  int start = 0, end = 0, offset = 0, page = 0;
  late int stop = passageEnd(widget.text, 0);
  int serial = 0;
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    speaker.setProgressHandler((_, a, b, word) {
      if (mounted && playing && a >= 0 && b >= a && offset + b <= stop) {
        setState(() {
          start = offset + a;
          end = offset + b;
        });
      }
    });
    speaker.setCompletionHandler(() {
      if (mounted && playing) {
        if (stop < widget.text.length) {
          setState(() {
            page = start = end = stop;
            stop = passageEnd(widget.text, page);
          });
          play();
        } else {
          setState(() {
            playing = false;
            start = end = page = 0;
            stop = passageEnd(widget.text, 0);
          });
        }
      }
    });
    speaker.setErrorHandler((_) {
      if (playing) failed();
    });
    play();
  }

  void failed() {
    if (mounted) {
      setState(() {
        playing = false;
        error = 'Check the speech voice and language in your device settings.';
      });
    }
  }

  Future<void> play() async {
    final request = ++serial;
    playing = true;
    offset = start;
    try {
      if (offset == 0 && RegExp(r'[\u0600-\u06ff]').hasMatch(widget.text)) {
        if (await speaker.isLanguageAvailable('ur-PK') == true) {
          await speaker.setLanguage('ur-PK');
        }
      } else if (offset == 0 &&
          await speaker.isLanguageAvailable('en-US') == true) {
        await speaker.setLanguage('en-US');
      }
      if (!mounted || request != serial) return;
      await speaker.setSpeechRate(speed * 0.5);
      if (!mounted || !playing || request != serial) return;
      if (await speaker.speak(
            widget.text.substring(offset, stop),
            focus: true,
          ) !=
          1) {
        failed();
      }
    } on Object {
      failed();
    }
  }

  void pause() {
    serial++;
    playing = false;
    speaker.stop().catchError((_) => 0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) setState(pause);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pause();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      scrollable: true,
      title: const Text('Read aloud'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: text.substring(page, start)),
                TextSpan(
                  text: text.substring(start, end),
                  style: TextStyle(
                    backgroundColor: colors.primary,
                    color: colors.onPrimary,
                  ),
                ),
                TextSpan(text: text.substring(end, stop)),
              ],
            ),
            style: const TextStyle(height: 1.65, fontSize: 19),
          ),
          if (error != null)
            Text(error!)
          else ...[
            Text('Speed ${speed.toStringAsFixed(2)}×'),
            Slider(
              label: speed.toStringAsFixed(2),
              semanticFormatterCallback: (v) => v.toStringAsFixed(2),
              min: 0.5,
              max: 1.5,
              divisions: 20,
              value: speed,
              onChanged: (v) => setState(() {
                pause();
                speed = v;
              }),
            ),
          ],
        ],
      ),
      actions: [
        if (error == null)
          TextButton(
            onPressed: () => setState(() {
              if (playing) {
                pause();
              } else {
                play();
              }
            }),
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
