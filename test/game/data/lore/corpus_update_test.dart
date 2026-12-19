import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ava/game/data/lore/corpus_update.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

final _db = Uint8List.fromList(List.generate(5000, (i) => i % 251));

CorpusBuildManifest _manifest({
  String version = '4.10.2-LIVE.12881860',
  int schema = 9,
  DateTime? builtAt,
  Uint8List? bytes,
}) {
  final b = bytes ?? _db;
  return CorpusBuildManifest(
    corpusVersion: 10,
    schemaVersion: schema,
    gameVersion: version,
    sourceBuiltAt: DateTime.utc(2026, 10, 25),
    dbBuiltAt: builtAt ?? DateTime.utc(2026, 10, 25, 2),
    embeddingModel: 'm',
    counts: const {'ships': 299},
    bytes: b.length,
    sha256: sha256.convert(b).toString(),
    chunksEmbedded: 1,
    chunksReused: 0,
  );
}

/// The update site: serves [manifest] and [served] as the database.
MockClient _site(CorpusBuildManifest manifest, Uint8List served) => MockClient((req) async {
      if (req.url.path.endsWith('corpus.json')) return http.Response(manifest.encode(), 200);
      if (req.url.path.endsWith('universe.sqlite')) return http.Response.bytes(served, 200);
      return http.Response('', 404);
    });

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('ava_corpus_update'));
  tearDown(() => dir.deleteSync(recursive: true));

  File file(String name) => File(p.join(dir.path, name));

  group('judgeUpdate', () {
    const installed = {'gameVersion': '4.10.0', 'dbBuiltAt': '2026-10-18T13:27:03Z'};

    test('another game version, or a later build of the same one, is an update', () {
      expect(judgeUpdate(_manifest(), installed: installed, appSchemaVersion: 9),
          isA<CorpusUpdateAvailable>());
      expect(
          judgeUpdate(_manifest(version: '4.10.0'), installed: installed, appSchemaVersion: 9),
          isA<CorpusUpdateAvailable>(),
          reason: 'built after the installed one');
      expect(
          judgeUpdate(_manifest(version: '4.10.0', builtAt: DateTime.utc(2026, 10, 1)),
              installed: installed, appSchemaVersion: 9),
          isA<CorpusUpToDate>());
    });

    test('a newer format needs a newer app; an older one is nothing to install', () {
      expect(judgeUpdate(_manifest(schema: 10), installed: installed, appSchemaVersion: 9),
          isA<CorpusNeedsNewerApp>());
      expect(judgeUpdate(_manifest(schema: 8), installed: installed, appSchemaVersion: 9),
          isA<CorpusUpToDate>());
    });

    test('nothing installed: any readable build is an update', () {
      expect(judgeUpdate(_manifest(), installed: null, appSchemaVersion: 9), isA<CorpusUpdateAvailable>());
    });
  });

  test('check reads the published manifest; a broken site is a failed check, not a crash', () async {
    final ok = CorpusUpdater(universeDir: dir.path, appSchemaVersion: 9, client: _site(_manifest(), _db));
    expect(await ok.check(installed: null), isA<CorpusUpdateAvailable>());

    final down = CorpusUpdater(
        universeDir: dir.path, appSchemaVersion: 9, client: MockClient((_) async => http.Response('', 503)));
    expect(await down.check(installed: null), isA<CorpusCheckFailed>());

    final unpublished = CorpusUpdater(
        universeDir: dir.path, appSchemaVersion: 9, client: MockClient((_) async => http.Response('', 404)));
    expect(await unpublished.check(installed: null),
        isA<CorpusCheckFailed>().having((f) => f.reason, 'reason', 'no game data is published yet'));

    final garbled = CorpusUpdater(
        universeDir: dir.path,
        appSchemaVersion: 9,
        client: MockClient((_) async => http.Response(jsonEncode({'gameVersion': 'soon'}), 200)));
    expect(await garbled.check(installed: null), isA<CorpusCheckFailed>());
  });

  test('a verified download swaps in; the old database is kept and can come back', () async {
    file('universe.sqlite').writeAsStringSync('old');
    final updater = CorpusUpdater(universeDir: dir.path, appSchemaVersion: 9, client: _site(_manifest(), _db));
    final progress = <int>[];
    final part = await updater.download(_manifest(), onProgress: (got, _) => progress.add(got));
    expect(progress.last, _db.length);
    expect(file('universe.sqlite').readAsStringSync(), 'old', reason: 'untouched until the swap');

    // Halves installed by hand would be opened before the new file.
    file('game-live.sqlite').writeAsStringSync('half');
    file('online.sqlite').writeAsStringSync('half');
    updater.swapIn(part);
    expect(file('game-live.sqlite').existsSync(), isFalse);
    expect(file('online.sqlite').existsSync(), isFalse);
    expect(file('universe.sqlite').readAsBytesSync(), _db);
    expect(file('universe.previous.sqlite').readAsStringSync(), 'old');
    expect(updater.canRestore, isTrue);

    updater.restorePrevious();
    expect(file('universe.sqlite').readAsStringSync(), 'old');
    expect(file('universe.previous.sqlite').readAsBytesSync(), _db, reason: 'the restore can be undone too');
  });

  test('a download that doesn\'t match the manifest is refused and leaves nothing', () async {
    file('universe.sqlite').writeAsStringSync('old');
    final corrupted = Uint8List.fromList([..._db]..[10] = 0);
    final updater =
        CorpusUpdater(universeDir: dir.path, appSchemaVersion: 9, client: _site(_manifest(), corrupted));
    await expectLater(updater.download(_manifest()), throwsStateError);
    expect(file('universe.download.part').existsSync(), isFalse);
    expect(file('universe.sqlite').readAsStringSync(), 'old');

    final short = CorpusUpdater(
        universeDir: dir.path, appSchemaVersion: 9, client: _site(_manifest(), Uint8List.sublistView(_db, 0, 100)));
    await expectLater(short.download(_manifest()), throwsStateError);
    expect(file('universe.download.part').existsSync(), isFalse);
  });
}
