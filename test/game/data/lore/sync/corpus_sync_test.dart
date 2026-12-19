import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/installed_data.dart';
import 'package:ava/game/data/db/universe_open.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/data/lore/sync/corpus_fetcher.dart';
import 'package:ava/game/data/lore/sync/corpus_sync.dart';
import 'package:ava/game/data/lore/sync/sync_plan.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/usecases/ask_lore.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../../../support/tiny_corpus.dart';

void main() {
  late Directory tmp;
  late FakeSite site;
  late CorpusSync sync;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ava_sync');
    site = FakeSite(Directory(p.join(tmp.path, 'builds'))..createSync());
    sync = CorpusSync(appSupportDir: tmp.path, client: site.client, bundledDir: p.join(tmp.path, 'program'));
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<String> ask(String question) async {
    final files = sync.locate().files;
    if (files == null) return 'no data';
    final db = await openUniverse(files);
    try {
      final repo = DriftLoreRepository(db);
      await repo.warmUp();
      return (await AskLore(
                  repository: repo, session: LoreSession(), synthesizer: TemplateLoreSynthesizer(withOpeners: false))
              .ask(question, languageTag: 'en-US'))
          .answer;
    } finally {
      await db.close();
    }
  }

  const price = 'where can I buy a Panther Repeater?';

  /// Check, download, verify and switch, as the app does.
  Future<CorpusUpdateCheck> update() async {
    final check = await sync.check();
    if (check is! CorpusUpdateAvailable) return check;
    await sync.download(check);
    final good = await sync.verify(check);
    if (good.isNotEmpty) sync.store.use(good);
    sync.store.cleanUp();
    return check;
  }

  List<DataFile> kinds(CorpusUpdateCheck check) => [for (final f in (check as CorpusUpdateAvailable).files) f.kind];
  List<String> names() =>
      [for (final f in Directory(sync.store.dir).listSync()) p.basename(f.path)]..sort();

  test('an empty folder gets all three files and answers; then nothing is newer', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    expect(await ask(price), 'no data');

    expect(kinds(await update()), DataFile.values);
    expect(await ask(price), contains('12,500 aUEC'));
    expect(await ask('how heavy is the Gladius?'), contains('48'));
    final db = await openUniverse(sync.locate().files!);
    expect((await db.corpusMeta())['chunkCount'], '4', reason: 'the article is counted, and only once');
    await db.close();

    site.requests.clear();
    expect(await sync.check(), isA<CorpusUpToDate>());
    expect(site.requests, ['index.json']);
    expect(names().where((n) => n.endsWith('.sqlite')), hasLength(3));
    expect(names(), hasLength(5), reason: 'the files, installed.json and the index: ${names()}');
  });

  test('a new day\'s prices are the only download', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    await update();
    await site.publish(tinyOnline(price: 99));
    expect(kinds(await update()), [DataFile.online]);
    expect(await ask(price), contains('99 aUEC'));
    expect(sync.store.previousVersion('live'), isNull, reason: 'yesterday\'s prices are nothing to go back to');
    expect(names().where((n) => n.startsWith('online-')), hasLength(1));
  });

  test('new articles come once the site has them', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    await update();
    await site.publish(tinyOnline(article: 'Rewritten.')..['textsAt'] = '2027-01-02T00:00:00Z');
    expect(kinds(await update()), [DataFile.online, DataFile.articles]);
  });

  test('a download cut off goes on where it stopped, after a restart too', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    site.cutAfter = 1000;
    final check = await sync.check() as CorpusUpdateAvailable;
    await expectLater(sync.download(check), throwsA(isA<CorpusFetchFailed>()));
    expect(await ask(price), 'no data');

    sync = CorpusSync(appSupportDir: tmp.path, client: site.client, bundledDir: p.join(tmp.path, 'program'));
    await expectLater(sync.download(check), throwsA(isA<CorpusFetchFailed>()));
    expect(site.requests.last, endsWith('bytes=1000-'));
    site.cutAfter = null;
    final progress = <int>[];
    await sync.download(check, onProgress: (got, total) {
      expect(total, check.bytes);
      progress.add(got);
    });
    expect(site.requests.where((r) => r.endsWith('bytes=2000-')), hasLength(1));
    expect(progress.last, check.bytes);
    await update();
    expect(await ask(price), contains('12,500 aUEC'));
  });

  test('a server that sends the whole file again is taken at its word', () async {
    await site.publish(tinyGame());
    site.cutAfter = 1000;
    final check = await sync.check() as CorpusUpdateAvailable;
    await expectLater(sync.download(check), throwsA(isA<CorpusFetchFailed>()));
    site
      ..cutAfter = null
      ..ignoresRange = true;
    await update();
    expect(await ask('how heavy is the Gladius?'), contains('48'));
  });

  test('damaged, oversized or foreign answers are never used, and leave what is installed alone', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    await update();
    await site.publish(tinyOnline(price: 99));
    final check = await sync.check() as CorpusUpdateAvailable;
    for (final (what, tamper) in <(String, Uint8List Function(Uint8List))>[
      ('one byte off', (b) => Uint8List.fromList(b)..[b.length ~/ 2] ^= 1),
      ('too long', (b) => Uint8List.fromList([...b, ...b])),
      ('not the file', (b) => Uint8List.fromList(utf8.encode('<html>'.padRight(b.length)))),
    ]) {
      site.tamper = tamper;
      await expectLater(sync.download(check), throwsA(isA<CorpusFetchFailed>()), reason: what);
      expect(await ask(price), contains('12,500 aUEC'), reason: what);
      expect(names().where((n) => n.endsWith('.part') || n.endsWith('.new')), isEmpty, reason: what);
    }
    site.tamper = null;
    await update();
    expect(await ask(price), contains('99 aUEC'), reason: 'a bad delivery isn\'t a bad build');
  });

  group('a published build that doesn\'t work here', () {
    void dropTable(String table, File database) {
      sqlite3.open(database.path)
        ..execute('DROP TABLE $table')
        ..close();
    }

    test('is left out for good while the good part of the update goes in', () async {
      await site.publish(tinyGame());
      await site.publish(tinyOnline());
      await update();
      await site.publish(tinyGame(gun: 'Broken Repeater'), broken: (f) => dropTable('items', f));
      await site.publish(tinyOnline(price: 99));
      expect(kinds(await update()), [DataFile.game, DataFile.online]);
      expect(await ask(price), contains('99 aUEC'), reason: 'the old game data, the new price');
      expect(await sync.check(), isA<CorpusUpToDate>(), reason: 'not offered again');

      await site.publish(tinyGame(gun: 'Mended Repeater'));
      expect(kinds(await update()), [DataFile.game]);
      expect(await ask('where can I buy a Mended Repeater?'), contains('99 aUEC'));
    });

    test('with nothing else installed leaves nothing in use', () async {
      await site.publish(tinyGame(), broken: (f) => dropTable('lore_chunks', f));
      await site.publish(tinyOnline());
      await update();
      expect(sync.locate().files, isNull);
      expect(sync.store.installed.rejected, hasLength(1), reason: 'the prices did nothing wrong');
    });
  });

  test('a crash before the switch changes nothing; the next start finishes without downloading again', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    await update();
    await site.publish(tinyOnline(price: 99));
    final check = await sync.check() as CorpusUpdateAvailable;
    await sync.download(check); // … and the power goes
    expect(await ask(price), contains('12,500 aUEC'));

    // A half-written record of what is in use is no record.
    File(p.join(sync.store.dir, 'installed.json.new')).writeAsStringSync('{"form');
    sync = CorpusSync(appSupportDir: tmp.path, client: site.client, bundledDir: p.join(tmp.path, 'program'));
    site.requests.clear();
    await update();
    expect(site.requests, ['index.json']);
    expect(await ask(price), contains('99 aUEC'));
  });

  test('"Restore previous" goes back, stays back, and can be undone', () async {
    await site.publish(tinyGame());
    await update();
    expect(sync.store.previousVersion('live'), isNull);
    await site.publish(tinyGame(version: '4.11.0-LIVE.14000000'));
    await update();
    expect(sync.store.previousVersion('live'), kTinyVersion);

    sync.store.restorePrevious('live');
    expect(sync.store.previousVersion('live'), '4.11.0-LIVE.14000000');
    expect(await sync.check(), isA<CorpusUpToDate>(), reason: 'the pilot went back from it');
    sync.store.cleanUp();
    expect(await ask('how heavy is the Gladius?'), contains('48'));

    await site.publish(tinyGame(version: '4.11.1-LIVE.14100000'));
    expect(kinds(await sync.check()), [DataFile.game], reason: 'the next one is wanted');
    sync.store.restorePrevious('live');
    expect(sync.store.installed.current['game-live']!.gameVersion, '4.11.0-LIVE.14000000');
    expect(sync.store.installed.rejected, hasLength(1));
  });

  test('a file that no longer opens gives way to the one before, and the rest is fetched again', () async {
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    await update();
    await site.publish(tinyGame(version: '4.11.0-LIVE.14000000'));
    await update();
    sync.store.dropCurrent('live');
    expect(await ask('how heavy is the Gladius?'), contains('48'));
    expect(kinds(await update()), DataFile.values);
    expect(await ask(price), contains('12,500 aUEC'));
  });

  test('earlier versions\' single file answers until the new files are in, then goes', () async {
    final old = File(p.join(sync.store.dir, 'universe.sqlite'))..parent.createSync(recursive: true);
    final db = UniverseDatabase(NativeDatabase(old));
    await db.corpusMeta();
    await db.close();
    expect(sync.locate().files!.single, old.path);
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    expect(kinds(await update()), DataFile.values);
    expect(old.existsSync(), isFalse);
    expect(await ask(price), contains('12,500 aUEC'));
  });

  test('what the installer shipped answers from where it is, until something newer is published', () async {
    final program = Directory(p.join(tmp.path, 'program'))..createSync();
    await site.publish(tinyGame());
    await site.publish(tinyOnline());
    for (final n in ['game-live.sqlite', 'online.sqlite']) {
      File(p.join(tmp.path, 'builds', n)).copySync(p.join(program.path, n));
    }
    expect(await ask(price), contains('12,500 aUEC'));
    expect(await sync.check(), isA<CorpusUpToDate>(), reason: 'a bundled online half holds its own articles');
    await site.publish(tinyOnline(price: 99));
    expect(kinds(await update()), [DataFile.online, DataFile.articles]);
    expect(await ask(price), contains('99 aUEC'));
    expect(sync.locate().files!.game, startsWith(program.path));
  });

  test('why a check can\'t tell is said in plain words', () async {
    Future<String> reason() async => ((await sync.check()) as CorpusCheckFailed).reason;
    expect(await reason(), 'no game data is published yet');
    site.offline = true;
    expect(await reason(), contains('check your internet connection'));
    site.offline = false;
    for (final body in ['<html>', '{}', '{"format": 3}', '{"format": 2, "game": [{"schema": "x"}]}']) {
      site.misanswerIndex(body);
      expect(await reason(), contains('can\'t be read'), reason: body);
    }
    expect(sync.lastChecked, isNull, reason: 'none of those was an answer');
  });

  test('data only in a newer format asks for a newer A.V.A, and is never downloaded', () async {
    await site.publish(tinyGame(), schema: UniverseDatabase.kGameSchemaVersion + 1);
    await site.publish(tinyOnline());
    expect(await update(), isA<CorpusNeedsNewerApp>());
    expect(site.requests, ['index.json']);
  });

  test('an index pointing outside the site\'s own files is refused', () async {
    await site.publish(tinyGame());
    await sync.check();
    final body = (jsonDecode(File(p.join(sync.store.dir, 'index.cache.json')).readAsStringSync()) as Map)['body'] as String;
    for (final path in ['https://elsewhere.example/x.sqlite.gz', '../../x', 'files/../x.sqlite.gz']) {
      site.misanswerIndex(body.replaceFirst(RegExp(r'files/[0-9a-f]{64}\.sqlite\.gz'), path));
      expect(await sync.check(), isA<CorpusCheckFailed>(), reason: path);
    }
  });
}
