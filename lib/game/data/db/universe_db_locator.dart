import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'installed_data.dart';

/// The single-file corpus earlier versions placed here. Still opened, until
/// the first download replaces it (phase 6 of
/// `docs/corpus-auto-update-plan.md` drops it).
String universeDbPath(String appSupportDir) => p.join(universeDir(appSupportDir), kSingleDbName);

/// Where every game database file lives.
String universeDir(String appSupportDir) => p.join(appSupportDir, 'universe');

/// The whole corpus in one file, as published before it came in parts.
const String kSingleDbName = 'universe.sqlite';

/// The corpus as two files (`universe_open.dart`): one game half per channel,
/// and the online half every channel shares. A download splits the online
/// half's articles off ([DataFile]).
const String kOnlineDbName = 'online.sqlite';
const String kArticlesDbName = 'articles.sqlite';
String gameDbName(String channel) => 'game-$channel.sqlite';

/// The game channel whose data A.V.A answers from.
const String kDefaultChannel = 'live';

/// Where the installer puts the game data it ships: loose files next to
/// `ava.exe` (`tool/release.sh windows`), opened right there, read-only, until
/// a download replaces them. Never Flutter assets: SQLite needs a real file.
String bundledDataDir() => p.dirname(Platform.resolvedExecutable);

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
  /// No game data here: lore says it has none yet.
  missing,

  /// There is some, but only in another version's format: never opened.
  outdated,

  ready,
}

/// The files to open for [channel], and whether this app can. Each part comes
/// from the first place that has it in this app's format: what was downloaded
/// (`installed.json`), halves put there by hand (`refresh_corpus.ps1
/// -Install`), then what the installer shipped. With no game half anywhere,
/// the single file of an earlier version. A missing online half or articles
/// don't stop the game half from answering.
({CorpusState state, UniverseFiles? files}) locateUniverse(
  String appSupportDir, {
  required int gameSchema,
  required int onlineSchema,
  required int singleSchema,
  String channel = kDefaultChannel,
  String? bundledDir,
}) {
  final dir = universeDir(appSupportDir);
  final installed = InstalledData.read(dir).current;
  final found = <String>[];
  String? find(DataFile kind, String name, int schema) {
    for (final path in [
      if (installed[dataKey(kind, channel: channel)] case final file?) p.join(dir, file.file),
      p.join(dir, name),
      p.join(bundledDir ?? bundledDataDir(), name),
    ]) {
      final has = corpusSchemaVersion(path);
      if (has == schema) return path;
      if (has != null && kind == DataFile.game) found.add(path);
    }
    return null;
  }

  if (find(DataFile.game, gameDbName(channel), gameSchema) case final game?) {
    return (
      state: CorpusState.ready,
      files: UniverseFiles.parts(
        game: game,
        online: find(DataFile.online, kOnlineDbName, onlineSchema),
        articles: find(DataFile.articles, kArticlesDbName, onlineSchema),
      ),
    );
  }
  final single = universeDbPath(appSupportDir);
  if (corpusSchemaVersion(single) == singleSchema) {
    return (state: CorpusState.ready, files: UniverseFiles.single(single));
  }
  final anything = found.isNotEmpty || File(single).existsSync();
  return (state: anything ? CorpusState.outdated : CorpusState.missing, files: null);
}

/// The files to open: one per part, or a [single] file holding everything.
/// [online] and [articles] are null when they aren't installed yet, and
/// [articles] too when the online half holds its own.
class UniverseFiles {
  const UniverseFiles.parts({required String this.game, this.online, this.articles}) : single = null;
  const UniverseFiles.single(String this.single)
      : game = null,
        online = null,
        articles = null;

  final String? game;
  final String? online;
  final String? articles;
  final String? single;

  /// Prices, shops and mining spots are there to answer from.
  bool get hasOnline => single != null || online != null;

  /// The same files with [kind]'s replaced by [path].
  UniverseFiles replacing(DataFile kind, String path) => UniverseFiles.parts(
        game: kind == DataFile.game ? path : game!,
        online: kind == DataFile.online ? path : online,
        articles: kind == DataFile.articles ? path : articles,
      );

  @override
  bool operator ==(Object other) =>
      other is UniverseFiles &&
      other.game == game &&
      other.online == online &&
      other.articles == articles &&
      other.single == single;

  @override
  int get hashCode => Object.hash(game, online, articles, single);

  @override
  String toString() => single ?? '$game + ${online ?? 'no online half'}${articles == null ? '' : ' + $articles'}';
}

/// The corpus at [path]: a folder holding `game-<channel>.sqlite` (and
/// `online.sqlite`), the app's own `universe/` folder, or a single
/// `universe.sqlite` file. Null when none is there. What the tools and
/// benches take in `AVA_LORE_DB`.
UniverseFiles? universeFilesAt(String path, {String channel = kDefaultChannel}) {
  if (File(path).existsSync()) return UniverseFiles.single(path);
  final installed = InstalledData.read(path).current;
  String? find(DataFile kind, String name) => [
        if (installed[dataKey(kind, channel: channel)] case final file?) p.join(path, file.file),
        p.join(path, name),
      ].where((f) => File(f).existsSync()).firstOrNull;
  if (find(DataFile.game, gameDbName(channel)) case final game?) {
    return UniverseFiles.parts(
        game: game, online: find(DataFile.online, kOnlineDbName), articles: find(DataFile.articles, kArticlesDbName));
  }
  final single = p.join(path, kSingleDbName);
  return File(single).existsSync() ? UniverseFiles.single(single) : null;
}

/// [files] copied into [dir]: a tool reads its own copy, never the one a
/// running app has open.
UniverseFiles copyUniverse(UniverseFiles files, Directory dir) {
  String copy(String path) => File(path).copySync(p.join(dir.path, p.basename(path))).path;
  String? copyIf(String? path) => path == null ? null : copy(path);
  return files.single == null
      ? UniverseFiles.parts(game: copy(files.game!), online: copyIf(files.online), articles: copyIf(files.articles))
      : UniverseFiles.single(copy(files.single!));
}
