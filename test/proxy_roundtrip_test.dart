import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:neuro_script/core/app_config.dart';
import 'package:neuro_script/core/document_hash.dart';
import 'package:neuro_script/data/database/database.dart';
import 'package:neuro_script/data/models/ocr_models.dart';
import 'package:neuro_script/data/repositories/app_repositories.dart';
import 'package:neuro_script/services/proxy_service.dart';

void main() {
  // Opt in after dotnet build. Normal Flutter tests need no .NET SDK.
  if (!const bool.fromEnvironment('TEST_LOCAL_PROXY')) return;
  test('Dart client → ASP.NET demo → Drift → review cards', () async {
    const key = 'local-roundtrip-fixture';
    final server = await Process.start(
      'dotnet',
      [
        'server/NeuroScriptProxy/bin/Debug/net10.0/NeuroScriptProxy.dll',
        '--urls',
        'http://127.0.0.1:0',
      ],
      environment: {
        'ASPNETCORE_ENVIRONMENT': 'Development',
        'NEUROSCRIPT_PROXY_API_KEY': key,
      },
    );
    addTearDown(() async {
      server.kill();
      await server.exitCode.timeout(const Duration(seconds: 10));
    });
    final pattern = RegExp(r'http://127\.0\.0\.1:\d+');
    final output = server.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    final address = await output
        .firstWhere(pattern.hasMatch)
        .timeout(const Duration(seconds: 25));
    final client = ProxyService(
      config: AppConfig(
        proxyBaseUrl: pattern.firstMatch(address)![0]!,
        apiKey: key,
      ),
    );
    addTearDown(client.close);
    expect((await client.checkHealth())['status'], 'Healthy');
    const lines = [
      OcrLine(lineNumber: 1, text: 'Cell: unit of life'),
      OcrLine(lineNumber: 2, text: 'Chlorophyll: green pigment'),
    ];
    final text = lines.map((l) => l.text).join('\n');
    final hash = DocumentHash.compute(text);
    final lesson = await client.generateLesson(
      noteHash: hash,
      ocrLines: lines,
      profileName: 'ADHD',
    );
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final note = await AppNoteRepository(db)
        .saveNote(rawOcrText: text, documentHash: hash);
    final repo = AppLessonRepository(db);
    final id = await repo.saveLesson(noteId: note, lesson: lesson);
    final saved = await repo.getLessonById(id);
    expect(saved!.meta.source, 'mock');
    expect(saved.flashcards.last.sourceLines, [2]);
    expect(saved.flashcards.last.answer, 'green pigment');
    expect(saved.conceptMap.edges.single.label, 'next in notes');
    expect(
      await AppReviewRepository(db).getReviewItemsForLesson(id),
      hasLength(2),
    );
  });
}
