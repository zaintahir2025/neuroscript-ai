import 'package:flutter/material.dart';
import 'package:neuro_script/features/splash/splash_screen.dart';
import 'package:neuro_script/features/capture/capture_screen.dart';
import 'package:neuro_script/features/ocr_review/ocr_review_screen.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:neuro_script/core/app_config.dart';
import 'package:neuro_script/core/models/profile_type.dart';
import 'package:neuro_script/data/database/database.dart';
import 'package:neuro_script/data/models/ocr_models.dart';
import 'package:neuro_script/features/capture/page_editor.dart';
import 'package:neuro_script/features/library/saved_scans.dart';
import 'package:neuro_script/features/providers.dart';
import 'package:neuro_script/services/proxy_service.dart';

void main() {
  testWidgets(
    'Startup blocks on read failure and cancelling reset preserves notes',
    (tester) async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      var completed = false;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            activeProfileProvider.overrideWith(
              (_) async => throw Exception('Locked'),
            ),
          ],
          child: MaterialApp(
            home: SplashScreen(onComplete: (_) => completed = true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsOneWidget);
      await tester.tap(find.text('Reset local data…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep my data'));
      await tester.pumpAndSettle();
      expect(completed, isFalse);
      expect(await db.select(db.sourceNotes).get(), isNotEmpty);
    },
  );
  testWidgets('Capture and transcript editor fit a small phone at 200%', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = AppDatabase.memory();
    addTearDown(db.close);
    for (final screen in const <Widget>[
      CaptureScreen(),
      OcrReviewScreen(
        initialLines: [
          OcrLine(lineNumber: 1, text: 'First line'),
          OcrLine(lineNumber: 2, text: 'Another line'),
        ],
      ),
    ]) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2),
              ),
              child: screen,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: screen.runtimeType.toString(),
      );
      await tester.pumpWidget(const SizedBox());
    }
  });
  test('Rotate before cropping in the preview coordinate system', () {
    final bytes = img.encodePng(img.Image(width: 40, height: 20));
    final output = img.decodeJpg(
      editPage((
        bytes: bytes,
        turns: 1,
        crop: const Rect.fromLTRB(0, 0, 0.5, 1),
      )),
    )!;
    expect([output.width, output.height], [10, 40]);
  });
  test('Saved scans include confirmed text before any lesson exists', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final notes = container.read(noteRepositoryProvider);
    for (var i = 0; i < 2; i++) {
      await notes.saveNote(
        rawOcrText: 'Term: definition',
        documentHash: 'hash',
      );
    }
    final subscription = container.listen(savedScansProvider, (_, _) {});
    addTearDown(subscription.close);
    final scans = await container.read(savedScansProvider.future);
    expect(scans.single.rawOcrText, 'Term: definition');
    expect(await container.read(allLessonsProvider.future), isEmpty);
  });
  test(
    'Accessibility preferences survive a profile change and provider restart',
    () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      ProviderContainer start() => ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      final before = start();
      final profile = before.read(profileRepositoryProvider);
      await profile.saveProfile(ProfileType.adhd);
      final notifier = before.read(accessibilityPreferencesProvider.notifier);
      notifier
        ..setTextScale(1.6)
        ..setReducedMotion(true)
        ..setHighContrast(true);
      await notifier.persist();
      await profile.saveProfile(ProfileType.autism);
      before.dispose();
      final after = start();
      addTearDown(after.dispose);
      after.read(accessibilityPreferencesProvider);
      await after.read(activeProfileProvider.future);
      final value = after.read(accessibilityPreferencesProvider);
      expect(value.textScale, 1.6);
      expect(value.highContrast && value.reducedMotion, isTrue);
    },
  );
  test('Shared build defaults to local storage and demo requires HTTPS', () {
    expect(const AppConfig().demoEnabled, isFalse);
    expect(
      const AppConfig(
        proxyBaseUrl: 'http://example.org',
        apiKey: 'test',
      ).demoEnabled,
      isFalse,
    );
    expect(
      const AppConfig(
        proxyBaseUrl: 'https://example.org',
        apiKey: 'test',
      ).demoEnabled,
      isTrue,
    );
  });
  test('Retry server failures, then reject incomplete lessons', () async {
    var requests = 0;
    final service = ProxyService(
      config: const AppConfig(apiKey: 'test'),
      httpClient: MockClient(
        (_) async => http.Response('{}', ++requests == 1 ? 503 : 200),
      ),
    );
    addTearDown(service.close);
    await expectLater(
      service.generateLesson(
        noteHash: 'hash',
        ocrLines: const [OcrLine(lineNumber: 1, text: 'Text')],
        profileName: 'ADHD',
      ),
      throwsA(
        isA<ProxyException>().having(
          (e) => e.errorCode,
          'code',
          'INVALID_RESPONSE',
        ),
      ),
    );
    expect(requests, 2);
  });
}
