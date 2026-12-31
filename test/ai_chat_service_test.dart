// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: test/ai_chat_service_test.dart
//
// Checks the on-device fallback, the direct Gemini request/response path,
// the Supabase Edge Function path, safety blocks and orchestration notices.
// ============================================================================

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:neuro_script/core/app_config.dart';
import 'package:neuro_script/core/models/profile_type.dart';
import 'package:neuro_script/core/models/reply_language.dart';
import 'package:neuro_script/services/ai_chat_service.dart';
import 'package:neuro_script/services/ai_orchestration.dart';
import 'package:neuro_script/services/ai_settings_service.dart';
import 'package:neuro_script/services/local_llm.dart';

class _FakeLocalLlm extends LocalLlm {
  _FakeLocalLlm({this.fail = false, this.delay = Duration.zero});

  final bool fail;
  final Duration delay;
  String? systemPrompt;
  List<Map<String, String>>? messages;

  @override
  Future<String> generate({
    required String systemPrompt,
    required List<Map<String, String>> messages,
    Duration timeout = const Duration(minutes: 4),
  }) async {
    this.systemPrompt = systemPrompt;
    this.messages = messages;
    if (delay > timeout) {
      throw TimeoutException('slow', timeout);
    }
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (fail) throw StateError('no model');
    return '## Big picture\nOn-device reply.';
  }
}

class _FakeConnectivity implements ConnectivityProbe {
  const _FakeConnectivity();
  @override
  Future<bool> canReach(String host) async => true;
}

CloudAiSettings _cloudSettings({
  String? key = 'test-key',
  bool consent = true,
}) => CloudAiSettings(apiKey: key, cloudConsent: consent, offlineOnly: false);

AiChatService _service({
  AppConfig config = const AppConfig(),
  CloudAiSettings? settings,
  http.Client? client,
  String? edgeToken,
  LocalLlm? local,
  ConnectivityProbe connectivity = const _FakeConnectivity(),
  Duration localTimeout = const Duration(minutes: 4),
}) {
  return AiChatService(
    config: config,
    settings: settings ?? _cloudSettings(key: null, consent: false),
    httpClient: client ?? MockClient((_) async => http.Response('', 500)),
    edgeAccessToken: edgeToken,
    localLlm: local,
    connectivity: connectivity,
    sleep: (d) async {},
    jitter: () => 0.0,
    localTimeout: localTimeout,
  );
}

void main() {
  test('uses on-device coach when no online AI is configured', () async {
    final service = _service();
    final reply = await service.send(
      history: const [
        ChatTurn(
          role: 'user',
          content: 'Water: H2O is made of hydrogen and oxygen.',
        ),
      ],
      profile: ProfileType.dyslexia,
      notesText: 'Water: H2O is made of hydrogen and oxygen.',
    );
    expect(reply.source, 'offline');
    expect(reply.text, contains('## Key ideas'));
  });

  test(
    'sends history and system prompt to Gemini and returns the reply',
    () async {
      late Map<String, dynamic> sent;
      final service = _service(
        config: const AppConfig(geminiModel: 'gemini-test-model'),
        settings: _cloudSettings(),
        client: MockClient((request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          expect(request.headers['x-goog-api-key'], 'test-key');
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': '## Big picture\nPlants make food.'},
                    ],
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final reply = await service.send(
        history: const [ChatTurn(role: 'user', content: 'Break down my notes')],
        profile: ProfileType.autism,
        notesText: 'Plants make food.',
      );
      expect(reply.source, 'gemini');
      expect(reply.text, contains('Big picture'));
      final system = sent['systemInstruction']['parts'][0]['text'] as String;
      expect(system, contains('literal language'));
      expect(system, contains('## Mind map'));
    },
  );

  test('falls back to on-device coach when Gemini fails', () async {
    final service = _service(
      config: const AppConfig(geminiModel: 'gemini-test-model'),
      settings: _cloudSettings(),
      client: MockClient((_) async => http.Response('down', 500)),
    );
    final reply = await service.send(
      history: const [ChatTurn(role: 'user', content: 'Earth: our planet.')],
      profile: ProfileType.adhd,
      notesText: 'Earth: our planet.',
    );
    expect(reply.source, 'offline');
    expect(reply.notice, contains('study coach'));
  });

  test('language choice is added to the Gemini system prompt', () async {
    late Map<String, dynamic> sent;
    final service = _service(
      config: const AppConfig(geminiModel: 'gemini-test-model'),
      settings: _cloudSettings(),
      client: MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'جواب'},
                  ],
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    await service.send(
      history: const [ChatTurn(role: 'user', content: 'Notes: Water is H2O.')],
      profile: ProfileType.dyslexia,
      notesText: 'Water is H2O.',
      language: ReplyLanguage.urdu,
    );
    final system = sent['systemInstruction']['parts'][0]['text'] as String;
    expect(system, contains('Urdu script'));
  });

  test('edge request sends the session token, style and language', () async {
    late Map<String, dynamic> sent;
    final service = _service(
      settings: _cloudSettings(key: null, consent: true),
      edgeToken: 'session-jwt',
      client: MockClient((request) async {
        expect(
          request.url.toString(),
          'https://tzkcgkdfykhhwvenfemc.supabase.co/functions/v1/ai-chat',
        );
        expect(request.headers['authorization'], 'Bearer session-jwt');
        expect(request.headers['apikey'], kSupabasePublishableKey);
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'reply': 'Theek hai',
            'provider': 'Supabase Edge Function',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final reply = await service.send(
      history: const [ChatTurn(role: 'user', content: 'Hello')],
      profile: ProfileType.adhd,
      notesText: '',
      language: ReplyLanguage.romanUrdu,
    );
    expect(sent['language'], 'roman_urdu');
    expect(sent['style'], ProfileType.adhd.answerStyle);
    expect(sent['clientVersion'], kAppVersion);
    expect((sent['messages'] as List).first['role'], 'user');
    expect(reply.source, 'edge');
    expect(reply.text, 'Theek hai');
  });

  test('edge failure falls back to the on-device coach', () async {
    final service = _service(
      settings: _cloudSettings(key: null, consent: true),
      edgeToken: 'session-jwt',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'errorCode': 'UNAUTHORIZED', 'message': 'Sign in'}),
          401,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    final reply = await service.send(
      history: const [ChatTurn(role: 'user', content: 'Earth: our planet.')],
      profile: ProfileType.adhd,
      notesText: 'Earth: our planet.',
    );
    expect(reply.source, 'offline');
    expect(reply.notice, contains('study coach'));
  });

  test('uses bundled local model when no online AI is configured', () async {
    final local = _FakeLocalLlm();
    final service = _service(local: local);
    final reply = await service.send(
      history: const [ChatTurn(role: 'user', content: 'Break down my notes')],
      profile: ProfileType.dyslexia,
      notesText: 'Water: H2O is made of hydrogen and oxygen.',
    );
    expect(reply.source, 'local');
    expect(reply.notice, isNull);
    expect(reply.text, contains('On-device reply'));
    expect(local.systemPrompt, contains('English only'));
    expect(local.systemPrompt, contains('## Big picture'));
    expect(
      local.messages!.last['content'],
      contains('Water: H2O is made of hydrogen and oxygen.'),
    );
  });

  test('slow local model times out and the coach answers', () async {
    final local = _FakeLocalLlm(delay: const Duration(milliseconds: 200));
    final service = _service(
      config: const AppConfig(geminiModel: 'gemini-test-model'),
      settings: _cloudSettings(),
      client: MockClient((_) async => http.Response('down', 500)),
      local: local,
      localTimeout: const Duration(milliseconds: 30),
    );
    final reply = await service.send(
      history: const [ChatTurn(role: 'user', content: 'Break down my notes')],
      profile: ProfileType.adhd,
      notesText: 'Water: H2O is made of hydrogen and oxygen.',
    );
    expect(reply.source, 'offline');
    expect(reply.notice, contains('study coach'));
    expect(reply.text, contains('## Key ideas'));
  });

  test(
    'Roman Urdu uses the coach and skips the English-only local model',
    () async {
      final local = _FakeLocalLlm();
      final service = _service(local: local);
      final reply = await service.send(
        history: const [ChatTurn(role: 'user', content: 'Break down my notes')],
        profile: ProfileType.dyslexia,
        notesText: 'Water: H2O is made of hydrogen and oxygen.',
        language: ReplyLanguage.romanUrdu,
      );
      expect(local.messages, isNull);
      expect(reply.source, 'offline');
      expect(reply.text, contains('Bari tasveer'));
    },
  );

  test('Urdu uses the coach and skips the English-only local model', () async {
    final local = _FakeLocalLlm();
    final service = _service(local: local);
    final reply = await service.send(
      history: const [ChatTurn(role: 'user', content: 'Break down my notes')],
      profile: ProfileType.autism,
      notesText: 'Earth is our planet.',
      language: ReplyLanguage.urdu,
    );
    expect(local.messages, isNull);
    expect(reply.source, 'offline');
    expect(reply.text, contains('بڑی تصویر'));
  });

  test('uses local model when Gemini reaches its limit', () async {
    final local = _FakeLocalLlm();
    final service = _service(
      config: const AppConfig(geminiModel: 'gemini-test-model'),
      settings: _cloudSettings(),
      client: MockClient((_) async => http.Response('rate limited', 429)),
      local: local,
    );
    final reply = await service.send(
      history: const [ChatTurn(role: 'user', content: 'Earth: our planet.')],
      profile: ProfileType.adhd,
      notesText: 'Earth: our planet.',
    );
    expect(reply.source, 'local');
    expect(reply.notice, contains('on-device model'));
    expect(local.systemPrompt, contains('English'));
  });

  test('Urdu notice explains the coach when Gemini fails', () async {
    final local = _FakeLocalLlm();
    final service = _service(
      config: const AppConfig(geminiModel: 'gemini-test-model'),
      settings: _cloudSettings(),
      client: MockClient((_) async => http.Response('rate limited', 429)),
      local: local,
    );
    final reply = await service.send(
      history: const [ChatTurn(role: 'user', content: 'Break down my notes')],
      profile: ProfileType.autism,
      notesText: 'Earth is our planet.',
      language: ReplyLanguage.urdu,
    );
    expect(local.messages, isNull);
    expect(reply.source, 'offline');
    expect(reply.notice, contains('English only'));
    expect(reply.notice, contains('study coach'));
    expect(reply.text, contains('بڑی تصویر'));
  });

  test('falls back to rule-based coach when the local model fails', () async {
    final local = _FakeLocalLlm(fail: true);
    final service = _service(
      config: const AppConfig(geminiModel: 'gemini-test-model'),
      settings: _cloudSettings(),
      client: MockClient((_) async => http.Response('down', 500)),
      local: local,
    );
    final reply = await service.send(
      history: const [ChatTurn(role: 'user', content: 'Earth: our planet.')],
      profile: ProfileType.adhd,
      notesText: 'Earth: our planet.',
    );
    expect(reply.source, 'offline');
    expect(reply.notice, contains('study coach'));
  });

  test('safety-blocked Gemini reply is not replaced by fallback', () async {
    final local = _FakeLocalLlm();
    final service = _service(
      config: const AppConfig(geminiModel: 'gemini-test-model'),
      settings: _cloudSettings(),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'no'},
                  ],
                },
                'finishReason': 'SAFETY',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
      local: local,
    );
    final reply = await service.send(
      history: const [ChatTurn(role: 'user', content: 'something')],
      profile: ProfileType.adhd,
      notesText: '',
    );
    expect(reply.source, 'safety');
    expect(local.messages, isNull);
  });

  test('offline-only settings never call the network', () async {
    var called = false;
    final service = _service(
      config: const AppConfig(geminiModel: 'gemini-test-model'),
      settings: const CloudAiSettings(
        apiKey: 'test-key',
        cloudConsent: false,
        offlineOnly: true,
      ),
      client: MockClient((_) async {
        called = true;
        return http.Response('no', 500);
      }),
    );
    final reply = await service.send(
      history: const [ChatTurn(role: 'user', content: 'Hello')],
      profile: ProfileType.adhd,
      notesText: '',
    );
    expect(called, isFalse);
    expect(reply.source, isNot('gemini'));
  });
}
