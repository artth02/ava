/// Opens the game database: its two halves together (`game-<channel>.sqlite`,
/// what the game's files describe, and `online.sqlite`, prices, mining spots
/// and articles, whose articles a download brings as a file of their own), or the
/// single `universe.sqlite` that held it all before.
///
/// The halves are one database to everything above this file. SQLite looks a
/// table up in `temp`, then the main file (game), then attached ones
/// (online, articles), so a table in one half is found by its plain name, joins across
/// both included. The two tables in both, `locations` and `lore_chunks`, get a
/// temporary view of the same name over all of them. The files are opened
/// read-only: nothing here can change them.
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';

import 'database.dart';
import 'universe_db_locator.dart';

export 'universe_db_locator.dart' show UniverseFiles, copyUniverse, universeFilesAt;

/// Online chunk ids start here, so the two halves' never meet.
const int kOnlineChunkIdBase = 1000000;

/// The tables more than one file holds rows of.
const _kShared = ['locations', 'lore_chunks'];

/// Opens [files]. With no online half its tables are there and empty, so
/// every query works and finds nothing.
Future<UniverseDatabase> openUniverse(UniverseFiles files) async {
  final single = files.single;
  if (single != null) return UniverseDatabase(NativeDatabase(File(single)));

  final emptyOnline = files.online == null ? await _onlineTables() : const <String>[];
  final db = sqlite3.open(files.game!, mode: OpenMode.readOnly);
  var articlesAttached = false;
  try {
    _expectSchema(db, 'main', files.game!, UniverseDatabase.kGameSchemaVersion);
    if (files.online case final online?) {
      db.execute('ATTACH DATABASE ? AS online', [online]);
      _expectSchema(db, 'online', online, UniverseDatabase.kOnlineSchemaVersion);
    }
    // An online half straight from a build still holds its articles: the same
    // ones twice would crowd every search.
    final ownArticles = files.online != null && db.select('SELECT 1 FROM online.lore_chunks LIMIT 1').isNotEmpty;
    if (files.articles case final articles? when !ownArticles) {
      db.execute('ATTACH DATABASE ? AS articles', [articles]);
      _expectSchema(db, 'articles', articles, UniverseDatabase.kOnlineSchemaVersion);
      articlesAttached = true;
    }
    for (final t in _kShared) {
      final schemas = [
        'main',
        if (files.online != null) 'online',
        if (articlesAttached && t == 'lore_chunks') 'articles',
      ];
      if (schemas.length == 1) continue;
      // Named columns: a view over `*` would pair them by position.
      final columns = [for (final r in db.select('PRAGMA main.table_info($t)')) '"${r['name']}"'].join(', ');
      db.execute('CREATE TEMP VIEW $t AS '
          '${[for (final s in schemas) 'SELECT $columns FROM $s.$t'].join(' UNION ALL ')}');
    }
    for (final sql in emptyOnline) {
      db.execute(sql);
    }
  } catch (_) {
    db.close();
    rethrow;
  }
  return UniverseDatabase(
    // No migrations: each half was checked above, and neither is ours to change.
    NativeDatabase.opened(db, enableMigrations: false),
    onlineAttached: files.online != null,
    articlesAttached: articlesAttached,
    hasOnlineData: files.hasOnline,
  );
}

void _expectSchema(Database db, String schema, String path, int expected) {
  final found = db.select('PRAGMA $schema.user_version').single.values.single as int;
  if (found != expected) {
    throw StateError('$path is schema v$found, this app reads v$expected');
  }
}

/// `CREATE TEMP TABLE` for every table only the online half has.
Future<List<String>> _onlineTables() async {
  final raw = sqlite3.openInMemory();
  final db = UniverseDatabase(NativeDatabase.opened(raw), part: UniversePart.online);
  try {
    await db.corpusMeta(); // creates the tables
    return [
      for (final r in raw.select("SELECT name, sql FROM sqlite_master WHERE type = 'table' "
          "AND name NOT LIKE 'sqlite_%'"))
        if (!_kShared.contains(r['name']) && r['name'] != 'corpus_meta_table')
          (r['sql'] as String).replaceFirst('CREATE TABLE', 'CREATE TEMP TABLE'),
    ];
  } finally {
    await db.close();
  }
}
