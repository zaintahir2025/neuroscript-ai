import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

// The platform recognizer retains its first status listener across sessions.
class Dictation extends StatefulWidget {
  const Dictation(
    this.input, {
    required this.onActive,
    required this.language,
    super.key,
  });
  final TextEditingController input;
  final ValueChanged<bool> onActive;
  final String language;
  @override
  State<Dictation> createState() => _DictationState();
}

class _DictationState extends State<Dictation> with WidgetsBindingObserver {
  static final speech = SpeechToText();
  static _DictationState? owner;
  bool consent = false;
  bool active = false;
  int session = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (owner == this) {
      owner = null;
      speech.cancel();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && active) {
      speech.cancel();
      finish();
    }
  }

  void finish([bool error = false]) {
    if (!mounted || !active) return;
    session++;
    owner = null;
    setState(() => active = false);
    widget.onActive(false);
    if (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not hear you. Check mic permission and the speech language, or type instead.',
          ),
        ),
      );
    }
  }

  Future<void> toggle() async {
    if (active) {
      await speech.stop();
      finish();
      return;
    }
    if (!consent) {
      consent =
          await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Use voice typing?'),
              scrollable: true,
              content: const Text(
                'Your device may send audio to its speech service. Check the text before you send it to your tutor.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Type instead'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Use mic'),
                ),
              ],
            ),
          ) ??
          false;
      if (!mounted || !consent) return;
    }
    owner = this;
    final id = ++session;
    setState(() => active = true);
    widget.onActive(true);
    try {
      final ready = await speech.initialize(
        options: [SpeechToText.androidNoBluetooth],
        onError: (_) => owner?.finish(true),
        onStatus: (s) {
          if (s == 'done') owner?.finish();
        },
      );
      if (!mounted || session != id) return;
      if (!ready) {
        finish(true);
        return;
      }
      final prefix = widget.input.text.trim();
      final locale = switch (widget.language) {
        'Urdu' || 'Roman Urdu' => 'ur_PK',
        'English' => 'en_US',
        _ => null,
      };
      await speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: locale,
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 50),
          pauseFor: const Duration(seconds: 5),
          cancelOnError: true,
        ),
        onResult: (result) {
          if (!mounted || session != id) return;
          final text = String.fromCharCodes(
            ('$prefix ${result.recognizedWords}').trim().runes.take(1000),
          );
          widget.input.value = TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          );
          if (result.finalResult) finish();
        },
      );
    } on Object {
      if (session == id) finish(true);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: active ? 'Stop listening' : 'Speak instead of typing',
    icon: Icon(active ? Icons.stop_circle_outlined : Icons.mic_none),
    onPressed: toggle,
  );
}
