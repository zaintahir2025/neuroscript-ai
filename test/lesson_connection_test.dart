import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:neuro_script/core/app_config.dart';
import 'package:neuro_script/data/database/database.dart';
import 'package:neuro_script/features/providers.dart';
import 'package:neuro_script/features/settings/settings_screen.dart';
import 'package:neuro_script/services/proxy_service.dart';

void main() {
  for (final online in [false, true]) {
    testWidgets('Settings checks the server only on request, online=$online', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(540, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final config = AppConfig(apiKey: online ? 'test' : '');
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return http.Response('{"status":"Healthy","provider":"Gemini"}', 200);
      });
      addTearDown(client.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            appConfigProvider.overrideWithValue(config),
            proxyServiceProvider.overrideWith(
              (ref) async => ProxyService(config: config, httpClient: client),
            ),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(requests, isEmpty);
      final button = find.byTooltip('Check server connection');
      if (!online) {
        expect(button, findsNothing);
        expect(find.text('On-device lessons'), findsOneWidget);
        return;
      }
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(requests.single.url.path, '/health');
      expect(requests.single.method, 'GET');
      expect(requests.single.body, isEmpty);
      expect(requests.single.headers.containsKey('X-Api-Key'), isFalse);
      expect(find.textContaining('Server reachable.'), findsOneWidget);
    });
  }
}
