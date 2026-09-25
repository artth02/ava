import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// Path to the placed universe corpus DB — built offline by
/// `tool/lore/build_universe_db.dart`, or copied from the bundled seed
/// (below) by [placeCorpus].
String universeDbPath(String appSupportDir) =>
    p.join(appSupportDir, 'universe', 'universe.sqlite');

/// A corpus shipped as a loose file next to `ava.exe` — added to the Windows
/// Release folder by `tool/release.sh windows` (if the maintainer ran
/// `tool/lore/refresh_corpus.ps1` first) so Inno Setup's `[Files]` wildcard
/// picks it up automatically. Never a Flutter asset: Drift needs a real file
/// path, not `rootBundle` bytes.
String bundledUniverseDbPath() =>
    p.join(p.dirname(Platform.resolvedExecutable), 'universe.sqlite');

/// The schema version a corpus file was built with: SQLite's `user_version`
/// (Drift writes `schemaVersion` there on create), read straight from the
/// file header — a big-endian int32 at byte offset 60 — so a corpus from
/// another app version is recognised without ever opening it. Null when the
/// file is missing or isn't a SQLite database.
int? corpusSchemaVersion(String path) {
  final file = File(path);
  if (!file.existsSync()) return null;
  final raf = file.openSync();
  try {
    final header = raf.readSync(100);
    if (header.length < 100 || String.fromCharCodes(header, 0, 15) != 'SQLite format 3') {
      return null;
    }
    return ByteData.sublistView(header).getInt32(60, Endian.big);
  } finally {
    raf.closeSync();
  }
}

enum CorpusState {
  /// Nothing placed and nothing bundled — lore says "not installed".
  missing,

  /// A corpus is placed but was built for another schema version — never
  /// opened (Drift would throw on it).
  outdated,

  ready,
}

/// Puts the best available corpus in place and says whether this app can
/// open it. The bundled seed is copied over the placed file when nothing is
/// placed **or** the placed file's schema is older than the seed's (an app
/// update delivers a usable corpus); otherwise a placed corpus always wins —
/// a user-refreshed one is never overwritten by the seed, nor downgraded.
/// Nothing bundled (portable zip, dev builds, non-Windows) is a no-op.
///
/// [bundledPath] defaults to [bundledUniverseDbPath] — overridable so tests
/// don't depend on `Platform.resolvedExecutable`.
CorpusState placeCorpus(String appSupportDir,
    {required int appSchemaVersion, String? bundledPath}) {
  final placed = File(universeDbPath(appSupportDir));
  final seedPath = bundledPath ?? bundledUniverseDbPath();
  final seedSchema = corpusSchemaVersion(seedPath);
  if (seedSchema != null) {
    // An unreadable placed file counts as older than any seed.
    final placedSchema = placed.existsSync() ? (corpusSchemaVersion(placed.path) ?? -1) : null;
    if (placedSchema == null || placedSchema < seedSchema) {
      placed.parent.createSync(recursive: true);
      File(seedPath).copySync(placed.path);
    }
  }
  if (!placed.existsSync()) return CorpusState.missing;
  return corpusSchemaVersion(placed.path) == appSchemaVersion
      ? CorpusState.ready
      : CorpusState.outdated;
}
