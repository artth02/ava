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
}
