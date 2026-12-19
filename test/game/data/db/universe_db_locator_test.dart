import 'dart:io';
import 'dart:typed_data';

import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/installed_data.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// A file with just a SQLite header claiming [userVersion] — all the locator
/// ever reads.
File _corpusFile(String path, int userVersion) {
  final bytes = Uint8List(100);
  bytes.setAll(0, 'SQLite format 3\u0000'.codeUnits);
  ByteData.sublistView(bytes).setInt32(60, userVersion, Endian.big);
  final f = File(path)..parent.createSync(recursive: true);
  return f..writeAsBytesSync(bytes);
}

void main() {
  late Directory tmp;
  late String placed;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('universe_db_locator_');
    placed = universeDbPath(tmp.path);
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

  group('locateUniverse', () {
    String half(String name) => p.join(tmp.path, 'universe', name);
    String shipped(String name) => p.join(tmp.path, 'program', name);
    ({CorpusState state, UniverseFiles? files}) locate() => locateUniverse(tmp.path,
        gameSchema: 10, onlineSchema: 1, singleSchema: 4, bundledDir: p.join(tmp.path, 'program'));
    void download(Map<String, String> files) => InstalledData(current: {
          for (final e in files.entries) e.key: InstalledFile(file: e.value, sha256: 'a' * 64, gameVersion: '4.10.3'),
        }).write(p.join(tmp.path, 'universe'));

    test('downloaded files come first, then halves put there by hand, then what the installer shipped', () {
      _corpusFile(placed, 4);
      for (final (name, schema) in [('game-live.sqlite', 10), ('online.sqlite', 1)]) {
        _corpusFile(shipped(name), schema);
      }
      expect(locate().files, UniverseFiles.parts(game: shipped('game-live.sqlite'), online: shipped('online.sqlite')),
          reason: 'newer than an earlier version\'s single file');
      _corpusFile(half('game-live.sqlite'), 10);
      _corpusFile(half('online.sqlite'), 1);
      expect(locate().files, UniverseFiles.parts(game: half('game-live.sqlite'), online: half('online.sqlite')));

      _corpusFile(half('game-live-1.sqlite'), 10);
      _corpusFile(half('articles-1.sqlite'), 1);
      download({'game-live': 'game-live-1.sqlite', 'articles': 'articles-1.sqlite'});
      expect(
          locate().files,
          UniverseFiles.parts(
              game: half('game-live-1.sqlite'), online: half('online.sqlite'), articles: half('articles-1.sqlite')));
    });

    test('after an app update changes the format, the installer\'s own data takes over', () {
      _corpusFile(half('game-live-1.sqlite'), 9);
      download({'game-live': 'game-live-1.sqlite'});
      expect(locate(), (state: CorpusState.outdated, files: null));
      _corpusFile(shipped('game-live.sqlite'), 10);
      expect(locate().files!.game, shipped('game-live.sqlite'));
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

    test('a downloaded file that is gone, or a record that doesn\'t read, is as if it never was', () {
      download({'game-live': 'game-live-1.sqlite'});
      expect(locate(), (state: CorpusState.missing, files: null));
      for (final text in ['', '{}', '{"format":1,"current":{"game-live":{"file":"../../x"}}}']) {
        File(half('installed.json')).writeAsStringSync(text);
        expect(locate().state, CorpusState.missing, reason: text);
      }
    });

    test('nothing at all is missing', () => expect(locate(), (state: CorpusState.missing, files: null)));
  });
}
