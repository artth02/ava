import 'dart:io';
import 'dart:typed_data';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// A file with just a SQLite header claiming [userVersion] — all the locator
/// ever reads — plus a [tag] so a test can tell which copy ended up placed.
File _corpusFile(String path, int userVersion, {String tag = ''}) {
  final bytes = Uint8List(100 + tag.length);
  bytes.setAll(0, 'SQLite format 3\u0000'.codeUnits);
  ByteData.sublistView(bytes).setInt32(60, userVersion, Endian.big);
  bytes.setAll(100, tag.codeUnits);
  final f = File(path)..parent.createSync(recursive: true);
  return f..writeAsBytesSync(bytes);
}

String _tagOf(File f) => String.fromCharCodes(f.readAsBytesSync().skip(100));

void main() {
  late Directory tmp;
  late String placed;
  late String seed;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('universe_db_locator_');
    placed = universeDbPath(tmp.path);
    seed = p.join(tmp.path, 'bundle', 'universe.sqlite');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  group('corpusSchemaVersion', () {
    test('reads the schema Drift wrote into a real corpus file', () async {
      final path = p.join(tmp.path, 'real.sqlite');
      final db = UniverseDatabase(NativeDatabase(File(path)));
      await db.corpusMeta(); // forces create
      await db.close();

      expect(corpusSchemaVersion(path), UniverseDatabase.kSchemaVersion);
    });

    test('is null for a missing file or one that is not SQLite', () {
      expect(corpusSchemaVersion(p.join(tmp.path, 'nope.sqlite')), isNull);
      final junk = File(p.join(tmp.path, 'junk.sqlite'))..writeAsStringSync('x' * 200);
      expect(corpusSchemaVersion(junk.path), isNull);
    });
  });

  group('placeCorpus', () {
    test('missing when nothing is placed and nothing bundled', () {
      expect(placeCorpus(tmp.path, appSchemaVersion: 4, bundledPath: seed),
          CorpusState.missing);
    });

    test('copies the bundled seed when nothing is placed', () {
      _corpusFile(seed, 4, tag: 'seed');

      expect(placeCorpus(tmp.path, appSchemaVersion: 4, bundledPath: seed),
          CorpusState.ready);
      expect(_tagOf(File(placed)), 'seed');
    });

    test('an app update replaces an older placed corpus with the newer seed', () {
      _corpusFile(placed, 3, tag: 'old');
      _corpusFile(seed, 4, tag: 'seed');

      expect(placeCorpus(tmp.path, appSchemaVersion: 4, bundledPath: seed),
          CorpusState.ready);
      expect(_tagOf(File(placed)), 'seed');
    });

    test('never overwrites a placed corpus of the same schema (a user refresh wins)', () {
      _corpusFile(placed, 4, tag: 'refreshed');
      _corpusFile(seed, 4, tag: 'seed');

      placeCorpus(tmp.path, appSchemaVersion: 4, bundledPath: seed);

      expect(_tagOf(File(placed)), 'refreshed');
    });

    test('never downgrades a newer placed corpus to an older seed', () {
      _corpusFile(placed, 5, tag: 'newer');
      _corpusFile(seed, 4, tag: 'seed');

      expect(placeCorpus(tmp.path, appSchemaVersion: 4, bundledPath: seed),
          CorpusState.outdated);
      expect(_tagOf(File(placed)), 'newer');
    });

    test('an older placed corpus with no seed to replace it is outdated, not opened', () {
      _corpusFile(placed, 3);

      expect(placeCorpus(tmp.path, appSchemaVersion: 4, bundledPath: seed),
          CorpusState.outdated);
    });

    test('an unreadable placed file is replaced by a seed', () {
      File(placed)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('not a database');
      _corpusFile(seed, 4, tag: 'seed');

      expect(placeCorpus(tmp.path, appSchemaVersion: 4, bundledPath: seed),
          CorpusState.ready);
    });
  });

  group('locateUniverse', () {
    String half(String name) => p.join(tmp.path, 'universe', name);
    ({CorpusState state, UniverseFiles? files}) locate() => locateUniverse(tmp.path,
        gameSchema: 10, onlineSchema: 1, singleSchema: 4, bundledPath: seed);

    test('two halves win over the single file', () {
      _corpusFile(placed, 4);
      _corpusFile(half('game-live.sqlite'), 10);
      _corpusFile(half('online.sqlite'), 1);
      expect(locate().files,
          UniverseFiles.parts(game: half('game-live.sqlite'), online: half('online.sqlite')));
    });

    test('an online half missing, older or newer than this app reads is left out, the game half still opens', () {
      _corpusFile(half('game-live.sqlite'), 10);
      expect(locate().files!.hasOnline, isFalse);
      for (final schema in [0, 2]) {
        _corpusFile(half('online.sqlite'), schema);
        expect(locate().state, CorpusState.ready);
        expect(locate().files!.hasOnline, isFalse, reason: 'schema $schema');
      }
    });

    test('a game half in another format falls back to the single file, else is outdated', () {
      _corpusFile(half('game-live.sqlite'), 11);
      expect(locate(), (state: CorpusState.outdated, files: null));
      _corpusFile(placed, 4);
      expect(locate().files, UniverseFiles.single(placed));
    });

    test('nothing at all is missing', () => expect(locate(), (state: CorpusState.missing, files: null)));
  });
}
