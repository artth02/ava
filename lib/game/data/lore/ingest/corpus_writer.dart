/// Writes one half of the game database from the rows stage 1 fetched
/// (`draft_json.dart`) and their text's embeddings: the file, and the manifest
/// that says what it is. Pure Dart; where an embedding comes from is the
/// caller's business (`build_universe_db.dart` runs the model,
/// `build_online_db.dart` only ever reuses).
library;

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../db/database.dart';
import '../../db/universe_db_locator.dart';
import '../../db/universe_open.dart';
import '../../../domain/lore/place_guide.dart';
import 'corpus_build.dart';
import 'corpus_manifest.dart';
import 'draft_rows.dart';

EntityImagesCompanion _imageRow(Map<String, dynamic> i) {
  final image = ImageDraft(
    entityKind: EntityKind.values.byName(i['entityKind'] as String),
    entityId: i['entityId'] as String,
    url: i['url'] as String,
    thumbnailUrl: i['thumbnailUrl'] as String?,
    width: i['width'] as int?,
    height: i['height'] as int?,
    source: i['source'] as String,
  );
  return EntityImagesCompanion.insert(
    entityKind: image.entityKind.name,
    entityId: image.entityId,
    url: image.url,
    thumbnailUrl: Value(image.thumbnailUrl),
    width: Value(image.width),
    height: Value(image.height),
    source: image.source,
  );
}

EntityAttributesCompanion _attributeRow(Map<String, dynamic> a) {
  final kind = EntityKind.values.byName(a['entityKind'] as String);
  final measure = Measure.values.byName(a['measure'] as String);
  final value = MeasureValue.stored((a['number'] as num?)?.toDouble(), a['text'] as String?);
  if (measure.isText != value.isText) {
    throw StateError('${measure.name} of ${a['entityId']} has the wrong value type: $value');
  }
  return EntityAttributesCompanion.insert(
    entityKind: kind.name,
    entityId: a['entityId'] as String,
    measure: measure.name,
    numValue: Value(value.number),
    textValue: Value(value.text),
  );
}

void _insertGame(Batch batch, UniverseDatabase db, List<Map<String, dynamic>> Function(String) listOf) {
  batch.insertAll(db.manufacturers, [
    for (final m in listOf('manufacturers'))
      ManufacturersCompanion.insert(id: m['id'] as String, name: m['name'] as String),
  ], mode: InsertMode.insertOrReplace);
  batch.insertAll(db.items, [
    for (final i in listOf('items'))
      ItemsCompanion.insert(
        id: i['id'] as String,
        name: i['name'] as String,
        nameNorm: i['nameNorm'] as String,
        family: i['family'] as String,
        kind: i['kind'] as String,
        type: i['type'] as String,
        subType: Value(i['subType'] as String?),
        size: Value((i['size'] as num?)?.toInt()),
        grade: Value(i['grade'] as String?),
        manufacturerId: Value(i['manufacturerId'] as String?),
        description: i['description'] as String,
        listed: Value(i['listed'] as bool),
        baseVariant: Value(i['baseVariant'] as bool),
      ),
  ], mode: InsertMode.insertOrReplace);
  batch.insertAll(db.ships, [
    for (final s in listOf('ships'))
      ShipsCompanion.insert(
        id: s['id'] as String,
        name: s['name'] as String,
        nameNorm: s['nameNorm'] as String,
        manufacturerId: Value(s['manufacturerId'] as String?),
        role: s['role'] as String,
        career: Value(s['career'] as String?),
        sizeClass: Value(s['sizeClass'] as String?),
        description: s['description'] as String,
        hardpointSummary: s['hardpointSummary'] as String,
      ),
  ], mode: InsertMode.insertOrReplace);
  batch.insertAll(db.shipLoadouts, [
    for (final l in listOf('shipLoadouts'))
      ShipLoadoutsCompanion.insert(
        shipId: l['shipId'] as String,
        itemId: l['itemId'] as String,
        port: l['port'] as String,
      ),
  ], mode: InsertMode.insertOrReplace);
  batch.insertAll(db.ports, [
    for (final p in listOf('ports'))
      PortsCompanion.insert(
        ownerKind: EntityKind.values.byName(p['ownerKind'] as String).name,
        ownerId: p['ownerId'] as String,
        path: p['path'] as String,
        parentPath: Value(p['parentPath'] as String?),
        name: p['name'] as String,
        category: Value(p['category'] as String?),
        minSize: Value(p['minSize'] as int?),
        maxSize: Value(p['maxSize'] as int?),
        editable: p['editable'] as bool,
        stockItemId: Value(p['stockItemId'] as String?),
      ),
  ]);
  batch.insertAll(db.portTypes, [
    for (final p in listOf('ports'))
      for (final t in (p['types'] as List).cast<List<dynamic>>())
        PortTypesCompanion.insert(
          ownerKind: p['ownerKind'] as String,
          ownerId: p['ownerId'] as String,
          path: p['path'] as String,
          type: t[0] as String,
          subType: (t[1] as String?) ?? '',
        ),
  ]);
  batch.insertAll(db.commodities, [
    for (final c in listOf('commodities'))
      CommoditiesCompanion.insert(
        id: c['id'] as String,
        name: c['name'] as String,
        nameNorm: c['nameNorm'] as String,
        kind: c['kind'] as String,
      ),
  ], mode: InsertMode.insertOrReplace);
  batch.insertAll(db.entityAttributes, [for (final a in listOf('attributes')) _attributeRow(a)]);
  batch.insertAll(db.blueprints, [
    for (final b in listOf('blueprints'))
      BlueprintsCompanion.insert(
        id: b['id'] as String,
        name: b['name'] as String,
        nameNorm: b['nameNorm'] as String,
        outputItemId: Value(b['outputItemId'] as String?),
        outputType: b['outputType'] as String,
        grade: Value(b['grade'] as String?),
        craftSeconds: Value(b['craftSeconds'] as int?),
        defaultAvailable: b['defaultAvailable'] as bool,
      ),
  ]);
  batch.insertAll(db.blueprintIngredients, [
    for (final i in listOf('blueprintIngredients'))
      BlueprintIngredientsCompanion.insert(
        blueprintId: i['blueprintId'] as String,
        name: i['name'] as String,
        kind: i['kind'] as String,
        quantity: Value(i['quantity'] as int?),
        quantityScu: Value((i['quantityScu'] as num?)?.toDouble()),
      ),
  ]);
  batch.insertAll(db.missions, [
    for (final m in listOf('missions'))
      MissionsCompanion.insert(
        id: m['id'] as String,
        title: m['title'] as String,
        giver: Value(m['giver'] as String?),
        illegal: m['illegal'] as bool,
      ),
  ]);
  batch.insertAll(db.blueprintDrops, [
    for (final d in listOf('blueprintDrops'))
      BlueprintDropsCompanion.insert(
        blueprintId: d['blueprintId'] as String,
        missionId: d['missionId'] as String,
        poolId: d['poolId'] as String,
        dropChance: (d['dropChance'] as num).toDouble(),
        poolSize: d['poolSize'] as int,
      ),
  ]);
  batch.insertAll(db.gameIds, [
    for (final g in listOf('gameIds'))
      GameIdsCompanion.insert(
        entityKind: EntityKind.values.byName(g['entityKind'] as String).name,
        entityId: g['entityId'] as String,
        idType: GameIdType.values.byName(g['idType'] as String).name,
        value: g['value'] as String,
      ),
  ]);
}

void _insertOnline(Batch batch, UniverseDatabase db, List<Map<String, dynamic>> Function(String) listOf) {
  batch.insertAll(db.shops, [
    for (final s in listOf('shops'))
      ShopsCompanion.insert(
        id: s['id'] as String,
        name: s['name'] as String,
        locationId: Value(s['locationId'] as String?),
      ),
  ], mode: InsertMode.insertOrReplace);
  batch.insertAll(db.shopInventory, [
    for (final i in listOf('shopInventory'))
      ShopInventoryCompanion.insert(
        shopId: i['shopId'] as String,
        itemId: i['itemId'] as String,
        priceBuy: Value((i['priceBuy'] as num?)?.toDouble()),
        priceSell: Value((i['priceSell'] as num?)?.toDouble()),
        priceRent: Value((i['priceRent'] as num?)?.toDouble()),
      ),
  ], mode: InsertMode.insertOrReplace);
  batch.insertAll(db.mineableSites, [
    for (final m in listOf('mineableSites'))
      MineableSitesCompanion.insert(
        commodityId: m['commodityId'] as String,
        locationId: m['locationId'] as String,
        method: SiteMethod.values.byName(m['method'] as String).name,
        yieldPercent: Value((m['yieldPercent'] as num?)?.toDouble()),
        note: m['note'] as String,
      ),
  ]);
  batch.insertAll(db.entityImages, [for (final i in listOf('images')) _imageRow(i)]);
}

void _insertPlaces(Batch batch, UniverseDatabase db, List<Map<String, dynamic>> Function(String) listOf) {
  batch.insertAll(db.locations, [
    for (final l in listOf('locations'))
      LocationsCompanion.insert(
        id: l['id'] as String,
        name: l['name'] as String,
        nameNorm: l['nameNorm'] as String,
        kind: l['kind'] as String,
        parentId: Value(l['parentId'] as String?),
      ),
  ], mode: InsertMode.insertOrReplace);
}

/// This build was given no embedding model and can't do without one.
class NeedsEmbeddingModel implements Exception {
  const NeedsEmbeddingModel(this.why);
  final String why;

  @override
  String toString() => 'needs the embedding model: $why';
}

/// Embeds texts ("title\n\nbody" each) into vectors of
/// [kEmbeddingDimensions] floats, as stored bytes.
typedef EmbedTexts = Future<List<Uint8List>> Function(List<String> texts);

const int kEmbeddingDimensions = 384;
const int _kEmbedBatch = 64;

/// The files of a half in a build folder: `game-live.sqlite`,
/// `game-live.json`, and the last build under `.previous`.
class PartFiles {
  PartFiles(this.dir, this.part, {String channel = kDefaultChannel})
      : database = p.join(dir, part == UniversePart.game ? gameDbName(channel) : kOnlineDbName);

  final String dir;
  final UniversePart part;
  final String database;

  String get manifest => p.setExtension(database, '.json');
  String get previousDatabase => p.setExtension(database, '.previous.sqlite');
  String get previousManifest => p.setExtension(database, '.previous.json');
}

/// Every embedding in the database at [path] by [embeddingKey], and the model
/// that made them. Whatever its schema; nothing when it isn't readable.
({String? model, Map<String, Uint8List> vectors}) _storedVectors(String path) {
  if (!File(path).existsSync()) return (model: null, vectors: const {});
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    final model = db.select("SELECT value FROM corpus_meta_table WHERE key = 'embeddingModel'");
    if (model.isEmpty) return (model: null, vectors: const {});
    return (
      model: model.single['value'] as String,
      vectors: {
        for (final r in db.select('SELECT title, body, embedding FROM lore_chunks'))
          if ((r['embedding'] as Uint8List).length == kEmbeddingDimensions * 4)
            embeddingKey(r['title'] as String, r['body'] as String): r['embedding'] as Uint8List,
      },
    );
  } on SqliteException {
    return (model: null, vectors: const {});
  } finally {
    db.close();
  }
}

/// Builds one half from [json] (`normalized-<part>.json`) into [outDir] and
/// returns its manifest, written beside it.
///
/// Text that hasn't changed since the last build keeps its embedding: from
/// this half's last file, or from a single-file `universe.sqlite` in the same
/// folder. The rest goes through [embed], made by the model [modelHash]
/// names. With no [embed] the build reuses only, and throws
/// [NeedsEmbeddingModel] if any text is new: a daily price build must not need the model.
///
/// The new file takes its place only once it is whole; the one it replaces
/// becomes `.previous`.
Future<CorpusBuildManifest> writeCorpusPart(
  Map<String, dynamic> json, {
  required String outDir,
  String? modelHash,
  EmbedTexts? embed,
  void Function(String) log = _silent,
}) async {
  if ((embed == null) != (modelHash == null)) throw ArgumentError('an embedder comes with its model hash');
  if (json['corpusVersion'] != kCorpusVersion) {
    throw StateError('the fetched rows are corpus v${json['corpusVersion']}, this builder writes '
        'v$kCorpusVersion: fetch again');
  }
  final part = UniversePart.values.byName(json['part'] as String);
  final gameVersion = json['gameVersion'] as String;
  final channel = json['channel'] as String?;
  if ((part == UniversePart.game) != (channel != null)) {
    throw StateError('a game half names its channel, an online half has none (got "$channel")');
  }
  final files = PartFiles(outDir, part, channel: channel ?? kDefaultChannel);
  List<Map<String, dynamic>> listOf(String key) => (json[key] as List).cast<Map<String, dynamic>>();

  final chunks = listOf('chunks');
  final stored = [
    for (final path in [files.database, p.join(outDir, kSingleDbName)]) _storedVectors(path),
  ];
  final model = modelHash ?? stored.map((s) => s.model).nonNulls.firstOrNull;
  if (model == null) throw NeedsEmbeddingModel('there is no earlier build in $outDir to take embeddings from');
  final reusable = {
    for (final s in stored.reversed)
      if (s.model == model) ...s.vectors,
  };
  final embeddings = [
    for (final c in chunks) reusable[embeddingKey(c['title'] as String, c['body'] as String)],
  ];
  final toEmbed = [for (final (i, e) in embeddings.indexed) if (e == null) i];
  if (toEmbed.isNotEmpty && embed == null) {
    throw NeedsEmbeddingModel('${toEmbed.length} texts are new or changed (the first: "${chunks[toEmbed.first]['title']}")');
  }
  log('embedding ${toEmbed.length} of ${chunks.length} texts (the rest unchanged)...');
  for (var b = 0; b < toEmbed.length; b += _kEmbedBatch) {
    final slice = toEmbed.skip(b).take(_kEmbedBatch).toList();
    final vectors = await embed!([for (final i in slice) '${chunks[i]['title']}\n\n${chunks[i]['body']}']);
    for (final (k, v) in vectors.indexed) {
      if (v.length != kEmbeddingDimensions * 4) {
        throw StateError('the embedder returned ${v.length ~/ 4} dimensions, expected $kEmbeddingDimensions');
      }
      embeddings[slice[k]] = v;
    }
    log('  ...${b + slice.length}/${toEmbed.length}');
  }

  Directory(outDir).createSync(recursive: true);
  final building = File('${files.database}.building');
  if (building.existsSync()) building.deleteSync();
  log('writing ${files.database}...');
  final db = UniverseDatabase(NativeDatabase(building), part: part);
  final builtAt = DateTime.now().toUtc();
  final counts = <String, int>{};
  try {
    final meta = <String, String>{
      'part': part.name,
      'corpusVersion': '$kCorpusVersion',
      'gameVersion': gameVersion,
      'embeddingModel': model,
      'embeddingDimensions': '$kEmbeddingDimensions',
      'byteOrder': 'LE',
      'sourceBuiltAt': json['builtAt'] as String,
      'dbBuiltAt': builtAt.toIso8601String(),
      'chunkCount': '${chunks.length}',
      ...switch (part) {
        UniversePart.game => {
            'channel': channel!,
            'sourceRevision': json['sourceRevision'] as String,
            'attribution': kScWikiAttribution,
          },
        UniversePart.online => {
            'textsAt': json['textsAt'] as String,
            'pricesAt': ?json['pricesAt'] as String?,
            PlaceGuide.metaKey: ?json[PlaceGuide.metaKey] as String?,
            'attributionPrices': kUexAttribution,
            'attributionMining': kStrataAttribution,
            'imageAttribution': kImageAttribution,
          },
      },
    };
    await db.batch((batch) {
      part == UniversePart.game ? _insertGame(batch, db, listOf) : _insertOnline(batch, db, listOf);
      _insertPlaces(batch, db, listOf);
      batch.insertAll(db.loreChunks, [
        for (final (i, c) in chunks.indexed)
          LoreChunksCompanion.insert(
            id: Value((part == UniversePart.online ? kOnlineChunkIdBase : 1) + i),
            kind: c['kind'] as String,
            entityRef: Value(c['entityRef'] as String?),
            title: c['title'] as String,
            body: c['body'] as String,
            sourceRef: c['sourceRef'] as String,
            license: c['license'] as String,
            embedding: embeddings[i]!,
          ),
      ]);
      batch.insertAll(db.corpusMetaTable, [
        for (final e in meta.entries) CorpusMetaTableCompanion.insert(key: e.key, value: e.value),
      ]);
    });
    await db.customStatement('VACUUM');
    for (final t in db.tablesOf(part)) {
      final row = await db.customSelect('SELECT COUNT(*) AS n FROM ${t.actualTableName}').getSingle();
      counts[t.actualTableName] = row.read<int>('n');
    }
  } finally {
    await db.close();
  }

  final bytes = building.readAsBytesSync();
  final manifest = CorpusBuildManifest(
    corpusVersion: kCorpusVersion,
    schemaVersion: db.schemaVersion,
    gameVersion: gameVersion,
    sourceBuiltAt: DateTime.parse(json['builtAt'] as String),
    dbBuiltAt: builtAt,
    embeddingModel: model,
    counts: counts,
    bytes: bytes.length,
    sha256: sha256.convert(bytes).toString(),
    chunksEmbedded: toEmbed.length,
    chunksReused: chunks.length - toEmbed.length,
    part: part,
    channel: channel,
    sourceRevision: json['sourceRevision'] as String?,
    changelog: json['changelog'] as Map<String, dynamic>?,
    textsAt: DateTime.tryParse(json['textsAt'] as String? ?? ''),
    pricesAt: DateTime.tryParse(json['pricesAt'] as String? ?? ''),
  );
  _rotate(files.database, files.previousDatabase);
  building.renameSync(files.database);
  _rotate(files.manifest, files.previousManifest);
  File(files.manifest).writeAsStringSync(manifest.encode());
  log('wrote ${files.database}: ${manifest.buildId}, ${bytes.length} bytes');
  return manifest;
}

void _silent(String _) {}

void _rotate(String path, String previous) {
  if (!File(path).existsSync()) return;
  if (File(previous).existsSync()) File(previous).deleteSync();
  File(path).renameSync(previous);
}

/// Joins two built halves back into the single `universe.sqlite` and
/// `corpus.json` that A.V.A before 1.105 downloads with "Check for updates".
Future<CorpusBuildManifest> combineCorpusParts(String outDir, {String channel = kDefaultChannel}) async {
  CorpusBuildManifest read(PartFiles f) => CorpusBuildManifest.parse(File(f.manifest).readAsStringSync());
  final game = PartFiles(outDir, UniversePart.game, channel: channel);
  final online = PartFiles(outDir, UniversePart.online);
  final g = read(game);
  final o = read(online);
  if (g.embeddingModel != o.embeddingModel) throw StateError('the halves were embedded by different models');

  final target = p.join(outDir, kSingleDbName);
  final building = File('$target.building');
  if (building.existsSync()) building.deleteSync();
  final raw = sqlite3.open(building.path);
  final db = UniverseDatabase(NativeDatabase.opened(raw));
  final counts = <String, int>{};
  // The newer half's: joining the same two again is not a newer build.
  final String builtAt = (g.dbBuiltAt.isAfter(o.dbBuiltAt) ? g : o).dbBuiltAt.toUtc().toIso8601String();
  try {
    await db.corpusMeta(); // creates the tables
    for (final (schema, files, part) in [('g', game, UniversePart.game), ('o', online, UniversePart.online)]) {
      raw.execute("ATTACH DATABASE ? AS $schema", [files.database]);
      for (final t in db.tablesOf(part).map((t) => t.actualTableName)) {
        final columns = [for (final r in raw.select('PRAGMA main.table_info($t)')) '${r['name']}'].join(', ');
        // Meta: the game half's own word wins where both say something.
        raw.execute('INSERT OR ${t == 'corpus_meta_table' ? 'IGNORE' : 'ABORT'} INTO main.$t ($columns) '
            'SELECT $columns FROM $schema.$t');
      }
      raw.execute('DETACH DATABASE $schema');
    }
    raw
      ..execute("UPDATE corpus_meta_table SET value = (SELECT COUNT(*) FROM lore_chunks) WHERE key = 'chunkCount'")
      ..execute("UPDATE corpus_meta_table SET value = ? WHERE key = 'dbBuiltAt'", [builtAt])
      ..execute("DELETE FROM corpus_meta_table WHERE key = 'part'")
      ..execute('VACUUM');
    for (final t in db.allTables.map((t) => t.actualTableName)) {
      counts[t] = raw.select('SELECT COUNT(*) AS n FROM $t').single['n'] as int;
    }
  } finally {
    await db.close();
  }
  final bytes = building.readAsBytesSync();
  final manifest = CorpusBuildManifest(
    corpusVersion: kCorpusVersion,
    schemaVersion: UniverseDatabase.kSchemaVersion,
    gameVersion: g.gameVersion,
    sourceBuiltAt: g.sourceBuiltAt,
    dbBuiltAt: DateTime.parse(builtAt),
    embeddingModel: g.embeddingModel,
    counts: counts,
    bytes: bytes.length,
    sha256: sha256.convert(bytes).toString(),
    chunksEmbedded: g.chunksEmbedded + o.chunksEmbedded,
    chunksReused: g.chunksReused + o.chunksReused,
  );
  _rotate(target, p.join(outDir, 'universe.previous.sqlite'));
  building.renameSync(target);
  final path = p.join(outDir, 'corpus.json');
  _rotate(path, p.join(outDir, 'corpus.previous.json'));
  File(path).writeAsStringSync(manifest.encode());
  return manifest;
}

/// [onlineDb] as the two files an app downloads: [prices] (everything but the
/// articles) and [articles] (their text and embeddings, most of the size and
/// new about once a month). Nothing in [articles] changes with the prices, so
/// the same articles make the same file. Throws unless every row is in one of
/// the two.
void splitOnlineHalf(String onlineDb, {required String prices, required String articles}) {
  for (final path in [prices, articles]) {
    if (File(path).existsSync()) File(path).deleteSync();
  }
  File(onlineDb).copySync(prices);
  int count(Database db, String table) => db.select('SELECT COUNT(*) AS n FROM $table').single['n'] as int;

  final db = sqlite3.open(articles);
  try {
    db.execute('ATTACH DATABASE ? AS online', [onlineDb]);
    for (final r in db.select("SELECT sql FROM online.sqlite_master WHERE sql IS NOT NULL "
        "AND tbl_name IN ('lore_chunks', 'corpus_meta_table') ORDER BY type DESC, name")) {
      db.execute(r['sql'] as String);
    }
    db
      ..execute('INSERT INTO main.lore_chunks SELECT * FROM online.lore_chunks ORDER BY id')
      ..execute('INSERT INTO main.corpus_meta_table SELECT * FROM online.corpus_meta_table WHERE key IN '
          "('corpusVersion', 'embeddingModel', 'embeddingDimensions', 'byteOrder', 'textsAt', 'chunkCount') ORDER BY key")
      ..execute("INSERT INTO main.corpus_meta_table (key, value) VALUES ('part', 'articles')");
    final total = count(db, 'online.lore_chunks');
    if (total == 0 || count(db, 'main.lore_chunks') != total) {
      throw StateError('$onlineDb: $total articles, ${count(db, 'main.lore_chunks')} copied');
    }
    final version = db.select('PRAGMA online.user_version').single.values.single;
    db
      ..execute('DETACH DATABASE online')
      ..execute('PRAGMA user_version = $version')
      ..execute('VACUUM');
  } finally {
    db.close();
  }

  final rest = sqlite3.open(prices);
  try {
    rest
      ..execute('DELETE FROM lore_chunks')
      ..execute("UPDATE corpus_meta_table SET value = '0' WHERE key = 'chunkCount'")
      ..execute('VACUUM');
  } finally {
    rest.close();
  }
}

/// Whether two online halves say the same: every row but the build's own
/// times, from the same game version and the same day's articles. A day
/// nothing changed publishes nothing.
bool sameOnlineData(String pathA, String pathB) {
  final db = sqlite3.open(pathA, mode: OpenMode.readOnly);
  try {
    db.execute('ATTACH DATABASE ? AS b', [pathB]);
    for (final t in corpusTables(UniversePart.online)) {
      List<String> columns(String schema) =>
          [for (final r in db.select('PRAGMA $schema.table_info($t)')) '${r['name']}'];
      final own = columns('main');
      if (own.join(',') != columns('b').join(',')) return false;
      final String rows;
      if (t == 'corpus_meta_table') {
        rows = "SELECT key, value FROM %.$t WHERE key NOT IN ('sourceBuiltAt', 'dbBuiltAt', 'pricesAt')";
      } else {
        // A chunk's id is only its place in the list.
        rows = 'SELECT ${own.where((c) => t != 'lore_chunks' || c != 'id').join(', ')} FROM %.$t';
      }
      final a = rows.replaceFirst('%', 'main');
      final b = rows.replaceFirst('%', 'b');
      int count(String query) => db.select('SELECT COUNT(*) AS n FROM ($query)').single['n'] as int;
      if (count(a) != count(b) || count('$a EXCEPT $b') > 0 || count('$b EXCEPT $a') > 0) return false;
    }
    return true;
  } finally {
    db.close();
  }
}

/// The names of the tables [part] holds.
List<String> corpusTables(UniversePart part) {
  final db = UniverseDatabase(LazyDatabase(() => throw StateError('never opened')), part: part);
  return [for (final t in db.tablesOf(part)) t.actualTableName];
}
