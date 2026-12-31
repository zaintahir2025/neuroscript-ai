// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/services/local_llm.dart
//
// On-device Qwen3 0.6B model manager and inference wrapper.
//
// - The model is never bundled in the APK and never downloaded silently.
// - The learner starts, pauses, resumes, verifies, imports or removes it from
//   Settings or initial setup.
// - The download uses the pinned Hugging Face revision, resumes with HTTP
//   Range, checks exact size and SHA-256, and keeps partial files separate.
// - Inference is single-flight, runs on CPU with a bounded context, uses the
//   model's Qwen chat template with thinking disabled, and cancels the native
//   generation on timeout before falling back to the rule-based coach.
// ============================================================================

import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:llamadart/llamadart.dart';
import 'package:path_provider/path_provider.dart';

/// Pinned metadata for the on-device model.
class ModelSpec {
  const ModelSpec({
    required this.downloadUrl,
    required this.fileName,
    required this.sizeBytes,
    required this.sha256Hex,
    required this.revision,
    required this.license,
  });

  final String downloadUrl;
  final String fileName;
  final int sizeBytes;
  final String sha256Hex;
  final String revision;
  final String license;
}

/// Qwen3 0.6B Q4_K_M from unsloth/Qwen3-0.6B-GGUF, pinned to the revision
/// whose file size and SHA-256 were checked on 2026-12-30.
const ModelSpec kQwen3ModelSpec = ModelSpec(
  downloadUrl:
      'https://huggingface.co/unsloth/Qwen3-0.6B-GGUF/resolve/'
      '50968a4468ef4233ed78cd7c3de230dd1d61a56b/Qwen3-0.6B-Q4_K_M.gguf',
  fileName: 'qwen3-0.6b-q4km.gguf',
  sizeBytes: 396705472,
  sha256Hex: 'ac2d97712095a558e31573f62f466a3f9d93990898b0ec79d7c974c1780d524a',
  revision: '50968a4468ef4233ed78cd7c3de230dd1d61a56b',
  license: 'Apache-2.0',
);

enum LocalModelState {
  unknown,
  notInstalled,
  downloading,
  paused,
  verifying,
  ready,
  incompatible,
  error,
}

class LocalModelStatus {
  const LocalModelStatus({
    required this.state,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.bytesPerSecond = 0,
    this.message = '',
  });

  final LocalModelState state;
  final int downloadedBytes;
  final int totalBytes;
  final double bytesPerSecond;
  final String message;

  double get progress =>
      totalBytes <= 0 ? 0 : (downloadedBytes / totalBytes).clamp(0.0, 1.0);

  bool get isBusy =>
      state == LocalModelState.downloading ||
      state == LocalModelState.verifying;

  LocalModelStatus copyWith({
    LocalModelState? state,
    int? downloadedBytes,
    int? totalBytes,
    double? bytesPerSecond,
    String? message,
  }) => LocalModelStatus(
    state: state ?? this.state,
    downloadedBytes: downloadedBytes ?? this.downloadedBytes,
    totalBytes: totalBytes ?? this.totalBytes,
    bytesPerSecond: bytesPerSecond ?? this.bytesPerSecond,
    message: message ?? this.message,
  );
}

class DeviceCapacity {
  const DeviceCapacity({
    required this.memoryOk,
    required this.freeBytes,
    this.online = true,
    this.wifi = false,
  });

  final bool memoryOk;
  final int freeBytes;
  final bool online;
  final bool wifi;
}

abstract interface class DeviceProbe {
  Future<DeviceCapacity?> read();
}

class MethodChannelDeviceProbe implements DeviceProbe {
  const MethodChannelDeviceProbe();

  static const MethodChannel _channel = MethodChannel('neuroscript/device');

  @override
  Future<DeviceCapacity?> read() async {
    try {
      final state = await _channel.invokeMapMethod<String, dynamic>('capacity');
      if (state == null) return null;
      return DeviceCapacity(
        memoryOk: state['memory'] == true,
        freeBytes: state['free'] is int ? state['free'] as int : 0,
        online: state['online'] == true,
        wifi: state['wifi'] == true,
      );
    } on Object {
      return null;
    }
  }
}

class LocalModelManager extends ChangeNotifier {
  LocalModelManager({
    this.spec = kQwen3ModelSpec,
    Future<Directory> Function()? supportDirectory,
    http.Client Function()? clientFactory,
    DeviceProbe? deviceProbe,
    bool? isAndroid,
    DateTime Function()? clock,
    this.partialExtraBytes = 24 * 1024 * 1024,
  }) : _supportDirectory = supportDirectory ?? getApplicationSupportDirectory,
       _clientFactory = clientFactory ?? http.Client.new,
       _probe = deviceProbe ?? const MethodChannelDeviceProbe(),
       _isAndroidOverride = isAndroid,
       _clock = clock ?? DateTime.now;

  final ModelSpec spec;
  final Future<Directory> Function() _supportDirectory;
  final http.Client Function() _clientFactory;
  final DeviceProbe _probe;
  final bool? _isAndroidOverride;
  final DateTime Function() _clock;

  /// Extra space kept free beyond the remaining model bytes.
  final int partialExtraBytes;

  LocalModelStatus _status = const LocalModelStatus(
    state: LocalModelState.unknown,
  );
  LocalModelStatus get status => _status;

  bool _busy = false;
  bool _downloadCancelled = false;
  bool _disposed = false;
  StreamIterator<List<int>>? _activeIterator;
  String? _verifiedPath;
  int? _verifiedSize;

  bool get _isAndroid => _isAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  Future<Directory> _directory() => _supportDirectory();

  Future<File> _targetFile() async =>
      File('${(await _directory()).path}/${spec.fileName}');

  Future<File> _partFile() async =>
      File('${(await _directory()).path}/${spec.fileName}.part');

  void _setStatus(LocalModelStatus value) {
    _status = value;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _downloadCancelled = true;
    unawaited(_activeIterator?.cancel());
    super.dispose();
  }

  /// Inspects the private model file and verifies its size and SHA-256.
  /// This never downloads anything.
  Future<bool> refresh() async {
    if (_busy) return _status.state == LocalModelState.ready;
    if (!_isAndroid) {
      _setStatus(
        const LocalModelStatus(
          state: LocalModelState.incompatible,
          message: 'On-device Qwen is available on Android only.',
        ),
      );
      return false;
    }
    try {
      final target = await _targetFile();
      final part = await _partFile();
      if (!await target.exists()) {
        _verifiedPath = null;
        _verifiedSize = null;
        if (await part.exists()) {
          final length = await part.length();
          _setStatus(
            LocalModelStatus(
              state: LocalModelState.paused,
              downloadedBytes: length,
              totalBytes: spec.sizeBytes,
              message: 'Download is incomplete. Tap Resume to continue.',
            ),
          );
        } else {
          _setStatus(
            LocalModelStatus(
              state: LocalModelState.notInstalled,
              totalBytes: spec.sizeBytes,
              message: 'The offline model is not downloaded yet.',
            ),
          );
        }
        return false;
      }
      final length = await target.length();
      if (length != spec.sizeBytes) {
        _verifiedPath = null;
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.error,
            downloadedBytes: length,
            totalBytes: spec.sizeBytes,
            message: 'The model file has the wrong size. Remove it and download again.',
          ),
        );
        return false;
      }
      _setStatus(
        LocalModelStatus(
          state: LocalModelState.verifying,
          downloadedBytes: length,
          totalBytes: spec.sizeBytes,
          message: 'Checking the model file…',
        ),
      );
      final digest = await _hashFile(target);
      if (digest != spec.sha256Hex) {
        _verifiedPath = null;
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.error,
            downloadedBytes: length,
            totalBytes: spec.sizeBytes,
            message: 'The model file is damaged or incomplete. Remove it and download again.',
          ),
        );
        return false;
      }
      _verifiedPath = target.path;
      _verifiedSize = length;
      _setStatus(
        LocalModelStatus(
          state: LocalModelState.ready,
          downloadedBytes: length,
          totalBytes: spec.sizeBytes,
          message: 'Ready. The on-device model works without internet.',
        ),
      );
      return true;
    } on Object {
      _setStatus(
        LocalModelStatus(
          state: LocalModelState.error,
          totalBytes: spec.sizeBytes,
          message: 'Could not check the model file. Try again.',
        ),
      );
      return false;
    }
  }

  /// True only when a verified model is present. Never starts a download.
  Future<bool> ensureReadyForInference() async {
    if (!_isAndroid) return false;
    final target = await _targetFile();
    if (_verifiedPath == target.path &&
        _verifiedSize == spec.sizeBytes &&
        await target.exists() &&
        await target.length() == spec.sizeBytes) {
      return true;
    }
    return refresh();
  }

  /// Path of the verified model, or null when it is not ready.
  Future<String?> readyPath() async {
    if (!await ensureReadyForInference()) return null;
    return _verifiedPath;
  }

  /// Starts or resumes the model download. Returns true when the model is
  /// ready after this call.
  Future<bool> startDownload() async {
    if (_busy) return false;
    _busy = true;
    _downloadCancelled = false;
    http.Client? client;
    RandomAccessFile? writer;
    try {
      if (!_isAndroid) {
        _setStatus(
          const LocalModelStatus(
            state: LocalModelState.incompatible,
            message: 'On-device Qwen is available on Android only.',
          ),
        );
        return false;
      }
      final target = await _targetFile();
      final part = await _partFile();
      final capacity = await _probe.read();
      if (capacity == null) {
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.error,
            totalBytes: spec.sizeBytes,
            message: 'Could not check this device. Try again.',
          ),
        );
        return false;
      }
      if (!capacity.memoryOk) {
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.incompatible,
            totalBytes: spec.sizeBytes,
            message: 'This device does not have enough free memory or a 64-bit CPU for the on-device model.',
          ),
        );
        return false;
      }

      // A complete-looking file that was never verified could be damaged.
      if (await target.exists()) {
        final size = await target.length();
        if (size == spec.sizeBytes) {
          if (await refresh()) return true;
          await target.delete();
        } else {
          await target.delete();
        }
      }

      var offset = await part.exists() ? await part.length() : 0;
      if (offset > spec.sizeBytes) {
        await part.delete();
        offset = 0;
      }
      final remaining = spec.sizeBytes - offset;
      final needed = remaining + partialExtraBytes;
      if (capacity.freeBytes > 0 && capacity.freeBytes < needed) {
        final mb = (needed / (1024 * 1024)).ceil();
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.error,
            downloadedBytes: offset,
            totalBytes: spec.sizeBytes,
            message: 'Free at least $mb MB of storage, then try again.',
          ),
        );
        return false;
      }

      if (offset == spec.sizeBytes && offset > 0) {
        return await _finishPart(part, target, offset);
      }

      _setStatus(
        LocalModelStatus(
          state: LocalModelState.downloading,
          downloadedBytes: offset,
          totalBytes: spec.sizeBytes,
          message: offset > 0 ? 'Resuming download…' : 'Downloading model…',
        ),
      );

      client = _clientFactory();
      final request = http.Request('GET', Uri.parse(spec.downloadUrl));
      request.headers['accept-encoding'] = 'identity';
      if (offset > 0) request.headers['range'] = 'bytes=$offset-';
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 30));
      if (response.request?.url.scheme != 'https' && response.request != null) {
        throw const FormatException('The model download must use HTTPS.');
      }
      if (response.statusCode == 416) {
        if (await part.exists()) await part.delete();
        throw const FormatException(
          'The partial download could not be resumed. Tap Resume to start again.',
        );
      }
      final bool resuming;
      if (response.statusCode == 206) {
        final range = response.headers['content-range'] ?? '';
        final match = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$')
            .firstMatch(range.trim());
        if (match == null) {
          throw const FormatException(
            'The server sent an invalid resume reply.',
          );
        }
        final start = int.parse(match.group(1)!);
        final total = int.parse(match.group(3)!);
        if (start != offset || total != spec.sizeBytes) {
          throw const FormatException(
            'The server sent a different model file. Try again.',
          );
        }
        resuming = true;
      } else if (response.statusCode == 200) {
        resuming = false;
        offset = 0;
        if (response.contentLength != null &&
            response.contentLength != spec.sizeBytes) {
          throw const FormatException(
            'The server sent a model file with the wrong size.',
          );
        }
      } else {
        throw FormatException(
          'Could not download the model (HTTP ${response.statusCode}).',
        );
      }

      writer = await part.open(
        mode: resuming ? FileMode.append : FileMode.write,
      );
      var downloaded = offset;
      final stopwatch = Stopwatch()..start();
      final iterator = StreamIterator<List<int>>(
        response.stream.timeout(const Duration(seconds: 60)),
      );
      _activeIterator = iterator;
      try {
        while (await iterator.moveNext()) {
          if (_downloadCancelled) break;
          final chunk = iterator.current;
          downloaded += chunk.length;
          if (downloaded > spec.sizeBytes) {
            throw const FormatException(
              'The model download was larger than expected.',
            );
          }
          await writer.writeFrom(chunk);
          final elapsedMs = stopwatch.elapsedMilliseconds;
          final speed = elapsedMs <= 0
              ? 0.0
              : (downloaded - offset) * 1000.0 / elapsedMs;
          final now = _clock();
          if (_lastProgressNotify == null ||
              now.difference(_lastProgressNotify!) >
                  const Duration(milliseconds: 150)) {
            _lastProgressNotify = now;
            _setStatus(
              _status.copyWith(
                state: LocalModelState.downloading,
                downloadedBytes: downloaded,
                totalBytes: spec.sizeBytes,
                bytesPerSecond: speed,
                message: resuming ? 'Resuming download…' : 'Downloading model…',
              ),
            );
          }
        }
      } finally {
        _activeIterator = null;
        await iterator.cancel();
      }
      await writer.close();
      writer = null;

      if (_downloadCancelled) {
        final length = await part.exists() ? await part.length() : 0;
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.paused,
            downloadedBytes: length,
            totalBytes: spec.sizeBytes,
            message: 'Download paused. Tap Resume to continue.',
          ),
        );
        return false;
      }
      final finalLength = await part.exists() ? await part.length() : 0;
      if (finalLength != spec.sizeBytes) {
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.error,
            downloadedBytes: finalLength,
            totalBytes: spec.sizeBytes,
            message: 'The download stopped before it finished. Tap Resume to continue.',
          ),
        );
        return false;
      }
      return await _finishPart(part, target, finalLength);
    } on Object catch (error) {
      await writer?.close().catchError((_) {});
      final part = await _partFile();
      final length = await part.exists() ? await part.length() : 0;
      if (_downloadCancelled) {
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.paused,
            downloadedBytes: length,
            totalBytes: spec.sizeBytes,
            message: 'Download paused. Tap Resume to continue.',
          ),
        );
      } else {
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.error,
            downloadedBytes: length,
            totalBytes: spec.sizeBytes,
            message: error is FormatException ? error.message : 'The download was interrupted. Check your connection and tap Retry.',
          ),
        );
      }
      return false;
    } finally {
      _activeIterator = null;
      client?.close();
      _busy = false;
    }
  }

  DateTime? _lastProgressNotify;

  Future<bool> _finishPart(File part, File target, int length) async {
    _setStatus(
      LocalModelStatus(
        state: LocalModelState.verifying,
        downloadedBytes: length,
        totalBytes: spec.sizeBytes,
        message: 'Checking the model file…',
      ),
    );
    final digest = await _hashFile(part);
    if (digest != spec.sha256Hex) {
      if (await part.exists()) await part.delete();
      _setStatus(
        LocalModelStatus(
          state: LocalModelState.error,
          totalBytes: spec.sizeBytes,
          message: 'The downloaded model did not match its checksum. Please download it again.',
        ),
      );
      return false;
    }
    if (await target.exists()) await target.delete();
    await part.rename(target.path);
    await _deleteOldModels(target.parent);
    _verifiedPath = target.path;
    _verifiedSize = length;
    _setStatus(
      LocalModelStatus(
        state: LocalModelState.ready,
        downloadedBytes: length,
        totalBytes: spec.sizeBytes,
        message: 'Ready. The on-device model works without internet.',
      ),
    );
    return true;
  }

  /// Stops an active download but keeps the partial file for a later resume.
  void pauseDownload() {
    if (_status.state != LocalModelState.downloading) return;
    _downloadCancelled = true;
    unawaited(_activeIterator?.cancel());
  }

  /// Verifies the installed model again.
  Future<bool> verifyModel() => refresh();

  /// Deletes the installed model and any partial download.
  Future<void> removeModel() async {
    _downloadCancelled = true;
    unawaited(_activeIterator?.cancel());
    final target = await _targetFile();
    final part = await _partFile();
    if (await target.exists()) await target.delete();
    if (await part.exists()) await part.delete();
    _verifiedPath = null;
    _verifiedSize = null;
    _setStatus(
      LocalModelStatus(
        state: LocalModelState.notInstalled,
        totalBytes: spec.sizeBytes,
        message: 'The offline model was removed from this device.',
      ),
    );
  }

  /// Copies a user-selected GGUF file into private storage and accepts it
  /// only when its size and SHA-256 match the pinned model.
  Future<bool> importFrom(String sourcePath) async {
    if (_busy) return false;
    _busy = true;
    _downloadCancelled = false;
    RandomAccessFile? writer;
    try {
      if (!_isAndroid) {
        _setStatus(
          const LocalModelStatus(
            state: LocalModelState.incompatible,
            message: 'On-device Qwen is available on Android only.',
          ),
        );
        return false;
      }
      final source = File(sourcePath);
      if (!await source.exists() || await source.length() != spec.sizeBytes) {
        throw const FormatException(
          'This is not the Qwen3 0.6B model file. The file size does not match.',
        );
      }
      final capacity = await _probe.read();
      if (capacity == null || !capacity.memoryOk) {
        _setStatus(
          LocalModelStatus(
            state: capacity == null
                ? LocalModelState.error
                : LocalModelState.incompatible,
            totalBytes: spec.sizeBytes,
            message: capacity == null
                ? 'Could not check this device. Try again.'
                : 'This device does not have enough free memory or a 64-bit CPU for the on-device model.',
          ),
        );
        return false;
      }
      if (capacity.freeBytes > 0 &&
          capacity.freeBytes < spec.sizeBytes + partialExtraBytes) {
        final mb = ((spec.sizeBytes + partialExtraBytes) / (1024 * 1024))
            .ceil();
        throw FormatException(
          'Free at least $mb MB of storage, then try again.',
        );
      }
      final part = await _partFile();
      final target = await _targetFile();
      if (await part.exists()) await part.delete();
      writer = await part.open(mode: FileMode.write);
      var copied = 0;
      _setStatus(
        LocalModelStatus(
          state: LocalModelState.verifying,
          totalBytes: spec.sizeBytes,
          message: 'Copying and checking the selected model…',
        ),
      );
      await for (final chunk in source.openRead()) {
        if (_downloadCancelled) break;
        copied += chunk.length;
        if (copied > spec.sizeBytes) {
          throw const FormatException('The selected model file is too large.');
        }
        await writer.writeFrom(chunk);
      }
      await writer.close();
      writer = null;
      if (_downloadCancelled) {
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.paused,
            downloadedBytes: copied,
            totalBytes: spec.sizeBytes,
            message: 'Import paused. Tap Import to try again.',
          ),
        );
        return false;
      }
      if (copied != spec.sizeBytes) {
        throw const FormatException('The selected model file was incomplete.');
      }
      return await _finishPart(part, target, copied);
    } on Object catch (error) {
      await writer?.close().catchError((_) {});
      if (error is FormatException) {
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.error,
            totalBytes: spec.sizeBytes,
            message: error.message,
          ),
        );
      } else {
        _setStatus(
          LocalModelStatus(
            state: LocalModelState.error,
            totalBytes: spec.sizeBytes,
            message: 'Could not import that file. Check storage and try again.',
          ),
        );
      }
      return false;
    } finally {
      _busy = false;
    }
  }

  Future<String> _hashFile(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  Future<void> _deleteOldModels(Directory dir) async {
    for (final name in const ['gemma-3-1b-it-q4km.gguf']) {
      try {
        final old = File('${dir.path}/$name');
        if (await old.exists()) await old.delete();
      } on Object {
        // Storage cleanup is best effort.
      }
    }
  }
}

/// Test seam for the native llama.cpp engine.
abstract interface class LocalEngineAdapter {
  Future<void> load(
    String modelPath, {
    required int contextSize,
    required int threads,
  });

  Future<String> generate({
    required String systemPrompt,
    required List<Map<String, String>> messages,
    required int maxTokens,
    required double temperature,
  });

  void cancel();

  Future<void> dispose();
}

class _LlamaEngineAdapter implements LocalEngineAdapter {
  LlamaEngine? _engine;

  @override
  Future<void> load(
    String modelPath, {
    required int contextSize,
    required int threads,
  }) async {
    _engine = await LlamaEngine.load(
      LlamaModel(ModelSource.path(modelPath)),
      params: ModelParams(
        contextSize: contextSize,
        gpuLayers: 0,
        numberOfThreads: threads,
        maxParallelSequences: 1,
      ),
    );
  }

  @override
  Future<String> generate({
    required String systemPrompt,
    required List<Map<String, String>> messages,
    required int maxTokens,
    required double temperature,
  }) {
    final engine = _engine;
    if (engine == null) throw StateError('The on-device model is not loaded.');
    final chat = <LlamaChatMessage>[
      LlamaChatMessage.fromText(role: LlamaChatRole.system, text: systemPrompt),
      for (final message in messages)
        LlamaChatMessage.fromText(
          role: message['role'] == 'assistant'
              ? LlamaChatRole.assistant
              : LlamaChatRole.user,
          text: message['content'] ?? '',
        ),
    ];
    return engine
        .create(
          chat,
          params: GenerationParams(
            maxTokens: maxTokens,
            temp: temperature,
            topK: 40,
            topP: 0.9,
          ),
          enableThinking: false,
        )
        .text();
  }

  @override
  void cancel() => _engine?.cancelGeneration();

  @override
  Future<void> dispose() async {
    final engine = _engine;
    _engine = null;
    await engine?.dispose();
  }
}

class LocalLlm {
  LocalLlm({
    LocalModelManager? manager,
    LocalEngineAdapter Function()? adapterFactory,
  }) : manager = manager ?? LocalModelManager(),
       _adapterFactory = adapterFactory ?? _LlamaEngineAdapter.new;

  static String get downloadUrl => kQwen3ModelSpec.downloadUrl;
  static String get fileName => kQwen3ModelSpec.fileName;
  static int get modelBytes => kQwen3ModelSpec.sizeBytes;
  static String get modelSha256 => kQwen3ModelSpec.sha256Hex;

  final LocalModelManager manager;
  final LocalEngineAdapter Function() _adapterFactory;

  bool _active = false;
  bool get isGenerating => _active;

  /// Generates one English reply with the verified on-device model.
  ///
  /// The model must already be downloaded. On timeout, native generation is
  /// cancelled and the engine is disposed before this future completes.
  Future<String> generate({
    required String systemPrompt,
    required List<Map<String, String>> messages,
    Duration timeout = const Duration(minutes: 4),
  }) async {
    if (_active) {
      throw StateError('The on-device model is already answering a message.');
    }
    _active = true;
    LocalEngineAdapter? adapter;
    try {
      final path = await manager.readyPath();
      if (path == null) {
        throw StateError(
          'The offline model is not ready. Download it in Settings.',
        );
      }
      adapter = _adapterFactory();
      await adapter.load(path, contextSize: 4096, threads: 2);

      final completer = Completer<String>();
      var timedOut = false;
      unawaited(
        adapter
            .generate(
              systemPrompt: systemPrompt,
              messages: messages,
              maxTokens: 800,
              temperature: 0.3,
            )
            .then(
              (value) {
                if (!completer.isCompleted) completer.complete(value);
              },
              onError: (Object error, StackTrace stack) {
                if (!completer.isCompleted) {
                  completer.completeError(error, stack);
                }
              },
            ),
      );

      final timer = Timer(timeout, () {
        timedOut = true;
        adapter?.cancel();
        Future<void>.delayed(const Duration(seconds: 5), () {
          if (!completer.isCompleted) {
            completer.completeError(
              TimeoutException('The on-device model took too long.', timeout),
            );
          }
        });
      });

      String raw;
      try {
        raw = await completer.future;
      } finally {
        timer.cancel();
      }
      if (timedOut) {
        throw TimeoutException('The on-device model took too long.', timeout);
      }
      final clean = stripThinking(raw).trim();
      if (clean.isEmpty) {
        throw StateError('The on-device model returned an empty reply.');
      }
      return clean;
    } finally {
      try {
        await adapter?.dispose();
      } on Object {
        // Disposal is best effort after an error or timeout.
      }
      _active = false;
    }
  }

  /// Removes reasoning tags if a model adds them. An unclosed reasoning block
  /// is dropped from the tag onward so internal reasoning is never shown.
  static String stripThinking(String text) {
    var out = text;
    for (final tag in const ['think', 'thinking', 'reasoning']) {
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
