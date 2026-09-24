import 'dart:io';

import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('universe_db_locator_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('isInstalled is false when nothing has been placed', () {
    expect(isInstalled(tmp.path), isFalse);
  });

  test('isInstalled is true once a file sits at universeDbPath', () {
    final dest = File(universeDbPath(tmp.path));
    dest.parent.createSync(recursive: true);
    dest.writeAsStringSync('not a real sqlite file, just a placeholder');

    expect(isInstalled(tmp.path), isTrue);
  });

  test('seedBundledCorpusIfMissing copies the bundled seed into place',
      () {
    final seed = File(p.join(tmp.path, 'universe.sqlite'))
      ..writeAsStringSync('seed bytes');

    seedBundledCorpusIfMissing(tmp.path, bundledPath: seed.path);

    expect(isInstalled(tmp.path), isTrue);
    expect(File(universeDbPath(tmp.path)).readAsStringSync(), 'seed bytes');
  });

  test('seedBundledCorpusIfMissing does nothing when no seed was bundled',
      () {
    seedBundledCorpusIfMissing(tmp.path,
        bundledPath: p.join(tmp.path, 'no_such_seed.sqlite'));

    expect(isInstalled(tmp.path), isFalse);
  });

  test('seedBundledCorpusIfMissing never overwrites an already-placed corpus',
      () {
    final dest = File(universeDbPath(tmp.path));
    dest.parent.createSync(recursive: true);
    dest.writeAsStringSync('the real, already-placed corpus');
    final seed = File(p.join(tmp.path, 'universe.sqlite'))
      ..writeAsStringSync('a stale bundled seed');

    seedBundledCorpusIfMissing(tmp.path, bundledPath: seed.path);

    expect(dest.readAsStringSync(), 'the real, already-placed corpus');
  });
}
