// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: lib/services/proxy_service.dart
//
// Description:
//   M3 HTTP client for the ASP.NET Core rate-limiting proxy gateway.
//
// Key Concepts:
//   - Authenticated Proxy Gateway: Sends `X-Api-Key` and `X-Install-Id`
//     headers over HTTPS and deserializes the canonical `LessonModel` JSON.
//   - Typed Error Handling: Surfaces HTTP 429 `RateLimitException` (with
//     `Retry-After`) and `ProxyException` without silent failures.
//   - Typed Error Handling: Surfaces proxy errors without silent fallback.
// ============================================================================

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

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
  }) : _client = httpClient ?? http.Client();

  final AppConfig config;
  final http.Client _client;
  final String installId;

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

  /// Sends the reviewed OCR transcript to the configured M3 proxy.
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
      'clientVersion': '0.3.0-m3',
    };

    try {
      final response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'X-Api-Key': config.apiKey,
              'X-Install-Id': installId,
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return LessonModel.fromJson(data);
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
        'Cannot reach the M3 proxy: $e',
        statusCode: 503,
        errorCode: 'NETWORK_ERROR',
      );
    } on TimeoutException {
      throw const ProxyException(
        'The M3 proxy connection timed out.',
        statusCode: 504,
        errorCode: 'TIMEOUT',
      );
    } on Object catch (e) {
      if (e is RateLimitException || e is ProxyException) rethrow;
      throw ProxyException(
        'Cannot connect to the M3 proxy: $e',
        statusCode: 503,
        errorCode: 'UNREACHABLE',
      );
    }
  }
}
