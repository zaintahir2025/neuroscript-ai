// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/local_llm.dart
//
// On-device language model fallback. The Qwen3 0.6B model is downloaded on
// the first local use and stored in private storage. After that first download
// the phone does not need the internet to answer with AI. Downloading instead
// of bundling keeps the APK small.
// ============================================================================

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:llamadart/llamadart.dart';
import 'package:path_provider/path_provider.dart';

class LocalLlm {
  const LocalLlm();

  /// Download location for the bundled model.
  static const String downloadUrl =
      'https://huggingface.co/unsloth/Qwen3-0.6B-GGUF/resolve/main/Qwen3-0.6B-Q4_K_M.gguf';

  /// Private copy on the phone.
  static const String fileName = 'qwen3-0.6b-q4km.gguf';

  /// Exact byte size of the model.
  static const int modelBytes = 396705472;

  /// SHA-256 of the model file, used to check the download.
  static const String modelSha256 =
      'ac2d97712095a558e31573f62f466a3f9d93990898b0ec79d7c974c1780d524a';

  /// Free storage needed before the first download.
  static const int _neededFreeBytes = 420000000;

  /// Old model copies removed after the new model is in place.
  static const List<String> _oldFileNames = ['gemma-3-1b-it-q4km.gguf'];

  static const MethodChannel _channel = MethodChannel('neuroscript/device');

  /// One copy at a time. The start-up copy and the chat fallback share it, so
  /// they never write the model file together.
  static Future<void>? _preparing;

  Future<File> _modelFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/$fileName');
  }

  /// Downloads the model to private storage when needed. Throws when the phone
  /// cannot run the model, so the caller can use the rule-based coach.
  Future<void> prepare() {
    final running = _preparing;
    if (running != null) return running;
    final task = _prepare();
    _preparing = task;
    task.then<void>(
      (_) {
        if (identical(_preparing, task)) _preparing = null;
      },
      onError: (Object _, StackTrace _) {
        if (identical(_preparing, task)) _preparing = null;
      },
    );
    return task;
  }

  Future<void> _prepare() async {
    if (!Platform.isAndroid) {
      throw UnsupportedError(
        'The on-device model is only available on Android.',
      );
    }
    final target = await _modelFile();
    if (await target.exists() && await target.length() == modelBytes) return;
    final state = await _channel.invokeMapMethod<String, dynamic>('capacity');
    if (state?['memory'] != true) {
      throw StateError('This phone does not have enough free memory.');
    }
    final free = state?['free'];
    if (free is int && free < _neededFreeBytes) {
      throw StateError('Free at least 420 MB of storage.');
    }
    final part = File('${target.path}.part');
    try {
      if (await part.exists()) await part.delete();
      final client = http.Client();
      try {
        final request = http.Request('GET', Uri.parse(downloadUrl));
        final response = await client
            .send(request)
            .timeout(const Duration(minutes: 15));
        if (response.statusCode != 200) {
          throw StateError('Could not download the on-device model.');
        }
        if (response.contentLength != null &&
            response.contentLength != modelBytes) {
          throw StateError('The downloaded model had the wrong size.');
        }
        final sink = part.openWrite();
        await response.stream.pipe(sink);
      } finally {
        client.close();
      }
      if (!await part.exists() || await part.length() != modelBytes) {
        throw StateError('The on-device model download was incomplete.');
      }
      final digest = await sha256.bind(part.openRead()).first;
      if (digest.toString() != modelSha256) {
        throw StateError('The downloaded model did not match.');
      }
      if (await target.exists()) await target.delete();
      await part.rename(target.path);
      await _deleteOldModels(target.parent);
    } on Object catch (_) {
      try {
        if (await part.exists()) await part.delete();
      } on Object catch (_) {
        // Cleanup is best effort.
      }
      rethrow;
    }
  }

  /// Removes the previous model file to give the storage space back.
  Future<void> _deleteOldModels(Directory dir) async {
    for (final name in _oldFileNames) {
      try {
        final old = File('${dir.path}/$name');
        if (await old.exists()) await old.delete();
      } on Object catch (_) {
        // Storage cleanup is best effort.
      }
    }
  }

  /// Writes a reply with the on-device model. Runs on the CPU with 2 threads
  /// to keep heat and memory low on phones.
  Future<String> generate({
    required String systemPrompt,
    required List<Map<String, String>> messages,
  }) async {
    await prepare();
    final target = await _modelFile();
    final engine = await LlamaEngine.load(
      LlamaModel(ModelSource.path(target.path)),
      params: const ModelParams(
        contextSize: 4096,
        gpuLayers: 0,
        numberOfThreads: 2,
      ),
    );
    try {
      final chat = <LlamaChatMessage>[
        LlamaChatMessage.fromText(
          role: LlamaChatRole.system,
          text: systemPrompt,
        ),
        for (final message in messages)
          LlamaChatMessage.fromText(
            role: message['role'] == 'assistant'
                ? LlamaChatRole.assistant
                : LlamaChatRole.user,
            text: message['content'] ?? '',
          ),
      ];
      final text = await engine
          .create(
            chat,
            params: const GenerationParams(maxTokens: 800, temp: 0.3),
            enableThinking: false,
          )
          .text();
      final clean = _stripThinking(text).trim();
      if (clean.isEmpty) {
        throw StateError('The on-device model returned an empty reply.');
      }
      return clean;
    } finally {
      await engine.dispose();
    }
  }

  /// Removes any reasoning block a model may add before the answer.
  static String _stripThinking(String text) {
    var out = text;
    for (final tag in ['think', 'thinking', 'reasoning']) {
      final pattern = RegExp(
        '<$tag>.*?</$tag>',
        dotAll: true,
        caseSensitive: false,
      );
      out = out.replaceAll(pattern, '');
      final open = RegExp('<$tag>', caseSensitive: false);
      if (open.hasMatch(out)) {
        out = out.substring(0, open.firstMatch(out)!.start);
      }
    }
    return out;
  }
}
