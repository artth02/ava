/// Keeps the game data up to date from the product site: looks for newer
/// files, fetches and checks them beside the ones in use, then switches
/// (`docs/corpus-auto-update-plan.md` §6.7). Nothing in use is ever changed or
/// moved, so a crash, a cut connection or a broken build at any point leaves
/// A.V.A answering as before. Asks the site for static files only.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../db/database.dart';
import '../../db/installed_data.dart';
import '../../db/universe_db_locator.dart';
import '../../db/universe_open.dart';
import '../drift_lore_repository.dart';
import 'corpus_fetcher.dart';
import 'corpus_index.dart';
import 'corpus_store.dart';
import 'sync_plan.dart';

/// Where published builds are served: the product site (GitHub Pages).
/// `.github/workflows/pages.yml` puts the newest ones there
/// (`tool/lore/assemble_site_data.dart`).
final Uri kCorpusUpdateBase = Uri.parse('https://artth02.github.io/ava/data/');

/// Whether the new files open and answer; the reason when they don't.
typedef CheckData = Future<String?> Function(UniverseFiles files, Iterable<String> changed);

class CorpusSync {
  CorpusSync({
    required String appSupportDir,
    http.Client? client,
    Uri? base,
    this.channel = kDefaultChannel,
    this.bundledDir,
    this.checkData = checkUniverse,
  })  : _appSupportDir = appSupportDir,
        _client = client ?? http.Client(),
        store = CorpusStore(universeDir(appSupportDir)) {
    _fetcher = CorpusFetcher(_client, base ?? kCorpusUpdateBase);
  }

  final String _appSupportDir;
  final http.Client _client;
  final CorpusStore store;
  final String channel;
  final String? bundledDir;
  final CheckData checkData;
  late final CorpusFetcher _fetcher;

  File get _cache => File(p.join(store.dir, 'index.cache.json'));

  /// When the site last answered a check; null before the first.
  DateTime? get lastChecked => DateTime.tryParse(_readCache()?['checkedAt'] as String? ?? '');

  ({CorpusState state, UniverseFiles? files}) locate() => locateUniverse(
        _appSupportDir,
        gameSchema: UniverseDatabase.kGameSchemaVersion,
        onlineSchema: UniverseDatabase.kOnlineSchemaVersion,
        singleSchema: UniverseDatabase.kSchemaVersion,
        channel: channel,
        bundledDir: bundledDir,
      );

  /// What the site has that is newer than what is in use. An unchanged index
  /// costs a few hundred bytes: its last text is kept with its ETag.
  Future<CorpusUpdateCheck> check() async {
    try {
      final cached = _readCache();
      final body = cached?['body'] as String?;
      final answer = await _fetcher.index(etag: body == null ? null : cached?['etag'] as String?);
      final text = answer?.body ?? body;
      if (text == null) throw const CorpusFetchFailed('the update site\'s answer makes no sense');
      final index = CorpusIndex.parse(text);
      _writeCache(text, answer == null ? cached!['etag'] as String? : answer.etag);
      return planSync(
        index,
        inUse: _inUse(),
        channel: channel,
        gameSchema: UniverseDatabase.kGameSchemaVersion,
        onlineSchema: UniverseDatabase.kOnlineSchemaVersion,
        rejected: store.installed.rejected,
      );
    } on CorpusFetchFailed catch (e) {
      return CorpusCheckFailed(e.reason);
    } on FormatException {
      return const CorpusCheckFailed('the update site\'s list of game data can\'t be read');
    }
  }

  /// Fetches every file of [update], whole and checked against its hash.
  /// Throws [CorpusFetchFailed]. What already arrived is kept for next time.
  Future<void> download(CorpusUpdateAvailable update, {void Function(int received, int total)? onProgress}) async {
    store.cleanUp(keep: update.files);
    var before = 0;
    for (final f in update.files) {
      await _fetcher.fetch(f, store.pathOf(f), onProgress: (got) => onProgress?.call(before + got, update.bytes));
      before += f.bytes;
    }
  }

  /// The downloaded files of [update] that open and answer, tried together
  /// with what is in use now. One that doesn't is never downloaded again;
  /// the others don't wait for it.
  Future<List<PublishedFile>> verify(CorpusUpdateAvailable update, {void Function(String)? log}) async {
    final now = locate().files;
    final parts = now?.single == null ? now : null;
    UniverseFiles? withFiles(UniverseFiles? start, List<PublishedFile> files) {
      var set = start;
      for (final f in files) {
        if (set == null) {
          if (f.kind != DataFile.game) return null;
          set = UniverseFiles.parts(game: store.pathOf(f));
        } else {
          set = set.replacing(f.kind, store.pathOf(f));
        }
      }
      return set;
    }

    final all = withFiles(parts, update.files);
    if (all != null && await checkData(all, update.files.map(store.pathOf)) == null) return update.files;

    final good = <PublishedFile>[];
    var set = parts;
    for (final f in update.files) {
      final next = withFiles(set, [f]);
      if (next == null) continue; // prices with no game data that opens
      final problem = await checkData(next, [store.pathOf(f)]);
      if (problem == null) {
        good.add(f);
        set = next;
      } else {
        log?.call('${f.kind.name} data for ${f.gameVersion} doesn\'t open, not using it: $problem');
        store.reject(f);
      }
    }
    return good;
  }

  Map<DataFile, InUse> _inUse() {
    final files = locate().files;
    // A single file is another format's; every part of it is replaced.
    if (files == null || files.single != null) return const {};
    return {
      for (final (kind, path) in [
        (DataFile.game, files.game),
        (DataFile.online, files.online),
        (DataFile.articles, files.articles),
      ])
        if (path != null) kind: ?_aboutFile(kind, path),
    };
  }

  Map<String, dynamic>? _readCache() {
    try {
      return _cache.existsSync() ? jsonDecode(_cache.readAsStringSync()) as Map<String, dynamic> : null;
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  void _writeCache(String body, String? etag) {
    Directory(store.dir).createSync(recursive: true);
    _cache.writeAsStringSync(
        jsonEncode({'checkedAt': DateTime.now().toUtc().toIso8601String(), 'etag': etag, 'body': body}));
  }

  void close() => _client.close();
}

/// What the file at [path] says about itself; null when it doesn't say.
InUse? _aboutFile(DataFile kind, String path) {
  try {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      final meta = {
        for (final r in db.select('SELECT key, value FROM corpus_meta_table')) r['key'] as String: r['value'] as String,
      };
      final at = DateTime.tryParse(meta[kind == DataFile.articles ? 'textsAt' : 'dbBuiltAt'] ?? '');
      if (at == null) return null;
      return (
        builtAt: at,
        holdsArticles: kind == DataFile.online && db.select('SELECT 1 FROM lore_chunks LIMIT 1').isNotEmpty,
      );
    } finally {
      db.close();
    }
  } on SqliteException {
    return null;
  }
}

/// Opens [files] the way the app does, on an isolate of its own: the [changed]
/// ones are whole databases, the names and texts load, and a few questions
/// find something. Null when all is well, else what isn't.
Future<String?> checkUniverse(UniverseFiles files, Iterable<String> changed) {
  final paths = changed.toList();
  return Isolate.run(() => _check(files, paths));
}

Future<String?> _check(UniverseFiles files, List<String> changed) async {
  try {
    for (final path in changed) {
      final db = sqlite3.open(path, mode: OpenMode.readOnly);
      try {
        final found = db.select('PRAGMA quick_check(1)').single.values.single;
        if (found != 'ok') return '${p.basename(path)}: $found';
      } finally {
        db.close();
      }
    }
    final db = await openUniverse(files);
    try {
      final repo = DriftLoreRepository(db);
      await repo.warmUp();
      final names = await db.allEntityNames();
      if (names.isEmpty) return 'it names nothing';
      if (repo.resolveEntities(names.first.name).isEmpty) return 'it can\'t find "${names.first.name}"';
      await db.corpusMeta();
      for (final table in ['ships', 'items', 'shop_inventory', 'mineable_sites', 'lore_chunks', 'locations']) {
        await db.customSelect('SELECT * FROM $table LIMIT 1').get();
      }
    } finally {
      await db.close();
    }
    return null;
  } on Object catch (e) {
    // Whatever it is, data that does this can't be used.
    return '$e';
  }
}
