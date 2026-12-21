// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: lib/services/proxy_service.dart
//
// Description:
//   HTTPS client for the optional lesson generation proxy.
//
// Key Concepts:
//   - Authenticated Proxy Gateway: Sends `X-Api-Key` and `X-Install-Id`
//     headers over HTTPS and deserializes the canonical `LessonModel` JSON.
//   - Typed Error Handling: Surfaces HTTP 429 `RateLimitException` (with
//     `Retry-After`) and other failures as `ProxyException`.
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../core/app_config.dart';
import '../data/models/lesson_model.dart';
import '../data/models/ocr_models.dart';

/// Typed exception for rate limit errors (HTTP 429).
class RateLimitException implements Exception {
  const RateLimitException(this.message, {this.retryAfterSeconds = 60});
  final String message;
  final int retryAfterSeconds;

  @override
  String toString() =>
      'RateLimitException: $message (Retry after: $retryAfterSeconds s)';
}

/// Typed exception for proxy server errors.
class ProxyException implements Exception {
  const ProxyException(this.message, {this.statusCode = 500, this.errorCode});
  final String message;
  final int statusCode;
  final String? errorCode;

  @override
  String toString() => 'ProxyException ($statusCode, $errorCode): $message';
}

/// Client service communicating with the M3 ASP.NET Core proxy.
class ProxyService {
  ProxyService({
    required this.config,
    http.Client? httpClient,
    this.installId = 'neuroscript-local-install-01',
  }) : _client = httpClient ?? _createClient();

  static http.Client _createClient() {
    const ca = String.fromEnvironment('PROXY_CA_PEM_BASE64');
    if (ca.isEmpty) return http.Client();
    // Private phone builds trust only their dedicated CA for this client.
    // Normal TLS hostname and expiry checks still apply.
    final context = SecurityContext(withTrustedRoots: false)
      ..setTrustedCertificatesBytes(base64Decode(ca));
    return IOClient(HttpClient(context: context));
  }

  final AppConfig config;
  final http.Client _client;
  final String installId;

  void close() => _client.close();

  Future<({String text, String result, List<int> sources})> teach({
    required List<String> lines,
    required String action,
    required String message,
    required String question,
    required List<String> history,
    required String style,
    required String language,
  }) async {
    if (!config.demoEnabled) throw const ProxyException('Offline');
    final response = await _client
        .post(
          Uri.parse('${config.proxyBaseUrl}/api/v1/lessons/generate'),
          headers: {
            'Content-Type': 'application/json',
            'X-Api-Key': config.apiKey,
            'X-Install-Id': installId,
          },
          body: jsonEncode({
            'mode': 'tutor',
            'lines': lines,
            'noteHash': 'session',
            'profile': 'custom',
            'clientVersion': kAppVersion,
            'tutor': {
              'action': action,
              'message': message,
              'question': question,
              'history': history,
              'style': style,
              'language': language,
            },
          }),
        )
        .timeout(const Duration(seconds: 55));
    if (response.statusCode == 429) {
      throw const RateLimitException('Please wait');
    }
    if (response.statusCode != 200) {
      throw ProxyException(
        'Tutor unavailable',
        statusCode: response.statusCode,
      );
    }
    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final sources = List<int>.from(data['sourceLines'] as List)
        .toSet()
        .toList();
    final result = data['result'] as String;
    final text = data['text'] as String;
    if (text.trim().isEmpty ||
        sources.any((i) => i < 1 || i > lines.length) ||
        (result == 'unsupported'
            ? sources.isNotEmpty
            : sources.isEmpty ||
                  !(action == 'grade'
                      ? const {'correct', 'retry'}.contains(result)
                      : result == 'answer'))) {
      throw const FormatException('Invalid tutor response');
    }
    return (text: text, result: result, sources: sources);
  }

  /// Checks proxy gateway availability.
  Future<Map<String, dynamic>> checkHealth() async {
    final uri = Uri.parse('${config.proxyBaseUrl}/health');
    try {
      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      throw ProxyException(
        'Proxy health check failed: ${response.statusCode}',
        statusCode: response.statusCode,
      );
    } on http.ClientException catch (e) {
      throw ProxyException('Cannot connect to proxy gateway: $e');
    } on TimeoutException {
      throw const ProxyException('Proxy health check timed out.');
    } on Object catch (e) {
      if (e is ProxyException) rethrow;
      throw ProxyException('Cannot connect to proxy gateway: $e');
    }
  }

  /// Sends the reviewed OCR transcript to the configured lesson proxy.
  Future<LessonModel> generateLesson({
    required String noteHash,
    required List<OcrLine> ocrLines,
    required String profileName,
    String mode = 'standard',
  }) async {
    final uri = Uri.parse('${config.proxyBaseUrl}/api/v1/lessons/generate');

    if (config.apiKey.isEmpty) {
      throw const ProxyException(
        'Proxy API key is not configured. Set API_KEY for this build.',
        statusCode: 401,
        errorCode: 'UNAUTHORIZED',
      );
    }

    final payload = {
      'noteHash': noteHash,
      'lines': ocrLines.map((line) => line.text).toList(),
      'profile': profileName,
      'mode': mode,
      'clientVersion': kAppVersion,
    };

    try {
      late http.Response response;
      for (var attempt = 0; ; attempt++) {
        response = await _client
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'X-Api-Key': config.apiKey,
                'X-Install-Id': installId,
              },
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 55));
        // A 502 may follow a billable generation. Avoid replaying it.
        if (response.statusCode != 503 || attempt == 2) break;
        await Future<void>.delayed(Duration(milliseconds: 250 << attempt));
      }

      if (response.statusCode == 200) {
        try {
          final data = jsonDecode(
            utf8.decode(response.bodyBytes),
          ) as Map<String, dynamic>;
          final meta = data['meta'] as Map<String, dynamic>;
          final map = data['conceptMap'] as Map<String, dynamic>;
          final lesson = LessonModel.fromJson(data);
          final nodes = lesson.conceptMap.nodes;
          final ids = nodes.map((n) => n.id).toSet();
          bool invalid(List<int> lines) =>
              lines.isEmpty || lines.any((n) => n < 1 || n > ocrLines.length);
          if (data['schemaVersion'] != 1 ||
              data['title'] is! String ||
              lesson.title.trim().isEmpty ||
              meta['profile'] != profileName ||
              !const {'mock', 'cloud'}.contains(meta['source']) ||
              meta['promptVersion'] is! String ||
              map['nodes'] is! List ||
              map['edges'] is! List ||
              ids.length != nodes.length ||
              nodes.any(
                (n) =>
                    n.id.isEmpty ||
                    n.label.trim().isEmpty ||
                    invalid(n.sourceLines),
              ) ||
              lesson.conceptMap.edges.any(
                (e) =>
                    !ids.contains(e.from) ||
                    !ids.contains(e.to) ||
                    e.label.isEmpty,
              ) ||
              lesson.flashcards.isEmpty ||
              lesson.flashcards.map((c) => c.id).toSet().length !=
                  lesson.flashcards.length ||
              lesson.flashcards.any(
                (c) =>
                    c.id.isEmpty ||
                    c.question.trim().isEmpty ||
                    c.answer.trim().isEmpty ||
                    invalid(c.sourceLines),
              ) ||
              (lesson.verificationQuestion != null &&
                  invalid(lesson.verificationQuestion!.sourceLines))) {
            throw const FormatException();
          }
          return lesson;
        } on Object {
          throw const ProxyException(
            'Invalid lesson response',
            statusCode: 502,
            errorCode: 'INVALID_RESPONSE',
          );
        }
      }
      if (response.statusCode == 429) {
        final retryAfter =
            int.tryParse(response.headers['retry-after'] ?? '60') ?? 60;
        throw RateLimitException(
          'Proxy rate limit exceeded. Please wait.',
          retryAfterSeconds: retryAfter,
        );
      }

      var errorDetail = 'Status ${response.statusCode}';
      String? errorCode;
      try {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        errorDetail = body['detail'] as String? ?? errorDetail;
        errorCode = body['errorCode'] as String?;
      } on FormatException catch (e) {
        debugPrint('Could not parse proxy error JSON: $e');
      } on Exception catch (e) {
        debugPrint('Could not read proxy error details: $e');
      }

      throw ProxyException(
        errorDetail,
        statusCode: response.statusCode,
        errorCode: errorCode,
      );
    } on http.ClientException catch (e) {
      throw ProxyException(
        'Cannot reach the lesson proxy: $e',
        statusCode: 503,
        errorCode: 'NETWORK_ERROR',
      );
    } on TimeoutException {
      throw const ProxyException(
        'The lesson proxy connection timed out.',
        statusCode: 504,
        errorCode: 'TIMEOUT',
      );
    } on Object catch (e) {
      if (e is RateLimitException || e is ProxyException) rethrow;
      throw ProxyException(
        'Cannot connect to the lesson proxy: $e',
        statusCode: 503,
        errorCode: 'UNREACHABLE',
      );
    }
  }
}
