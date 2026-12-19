import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// Path to the placed universe corpus DB — built offline by
/// `tool/lore/build_universe_db.dart`, or copied from the bundled seed
/// (below) by [placeCorpus].
String universeDbPath(String appSupportDir) => p.join(universeDir(appSupportDir), kSingleDbName);

/// Where every game database file lives.
String universeDir(String appSupportDir) => p.join(appSupportDir, 'universe');

/// The whole corpus in one file: what the installer bundles and "Check for
/// updates" downloads today.
const String kSingleDbName = 'universe.sqlite';

/// The corpus as two files (`universe_open.dart`): one game half per channel,
/// and the online half every channel shares.
const String kOnlineDbName = 'online.sqlite';
String gameDbName(String channel) => 'game-$channel.sqlite';

/// The game channel whose data A.V.A answers from.
const String kDefaultChannel = 'live';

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

/// The files to open for [channel], and whether this app can: the two halves
/// when the game one is installed in this app's format, else the single
/// file ([placeCorpus], seed included). An online half in another format
/// counts as not installed: the game half still answers.
({CorpusState state, UniverseFiles? files}) locateUniverse(
  String appSupportDir, {
  required int gameSchema,
  required int onlineSchema,
  required int singleSchema,
  String channel = kDefaultChannel,
  String? bundledPath,
}) {
  final game = p.join(universeDir(appSupportDir), gameDbName(channel));
  if (corpusSchemaVersion(game) == gameSchema) {
    final online = p.join(universeDir(appSupportDir), kOnlineDbName);
    return (
      state: CorpusState.ready,
      files: UniverseFiles.parts(game: game, online: corpusSchemaVersion(online) == onlineSchema ? online : null),
    );
  }
  final state = placeCorpus(appSupportDir, appSchemaVersion: singleSchema, bundledPath: bundledPath);
  return switch (state) {
    CorpusState.ready => (state: state, files: UniverseFiles.single(universeDbPath(appSupportDir))),
    CorpusState.missing when File(game).existsSync() => (state: CorpusState.outdated, files: null),
    _ => (state: state, files: null),
  };
}

/// The files to open: one half each, or a [single] file holding everything.
/// [online] is null when that half isn't installed yet.
class UniverseFiles {
  const UniverseFiles.parts({required String this.game, this.online}) : single = null;
  const UniverseFiles.single(String this.single)
      : game = null,
        online = null;

  final String? game;
  final String? online;
  final String? single;

  /// Prices, shops and mining spots are there to answer from.
  bool get hasOnline => single != null || online != null;

  @override
  bool operator ==(Object other) =>
      other is UniverseFiles && other.game == game && other.online == online && other.single == single;

  @override
  int get hashCode => Object.hash(game, online, single);

  @override
  String toString() => single ?? '$game + ${online ?? 'no online half'}';
}

/// The corpus at [path]: a folder holding `game-<channel>.sqlite` (and
/// `online.sqlite`), or a single `universe.sqlite` file. Null when neither is
/// there. What the tools and benches take in `AVA_LORE_DB`.
UniverseFiles? universeFilesAt(String path, {String channel = kDefaultChannel}) {
  if (File(path).existsSync()) return UniverseFiles.single(path);
  final game = p.join(path, gameDbName(channel));
  if (File(game).existsSync()) {
    final online = p.join(path, kOnlineDbName);
    return UniverseFiles.parts(game: game, online: File(online).existsSync() ? online : null);
  }
  final single = p.join(path, kSingleDbName);
  return File(single).existsSync() ? UniverseFiles.single(single) : null;
}

/// [files] copied into [dir]: a tool reads its own copy, never the one a
/// running app has open.
UniverseFiles copyUniverse(UniverseFiles files, Directory dir) {
  String copy(String path) => File(path).copySync(p.join(dir.path, p.basename(path))).path;
  return files.single == null
      ? UniverseFiles.parts(game: copy(files.game!), online: files.online == null ? null : copy(files.online!))
      : UniverseFiles.single(copy(files.single!));
}
