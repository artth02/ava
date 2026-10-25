/// Stage 2 of the lore corpus builder — a Flutter entrypoint, not `dart run`,
/// because `flutter_onnxruntime` is a platform-channel plugin that only works
/// inside a running Flutter engine (stage 1, `fetch_sources.dart`, stays pure
/// Dart for the same reason it can't load this).
///
///   powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1   # the usual way
///   flutter run -d windows --profile -t tool/lore/build_universe_db.dart \
///     --dart-define=AVA_LORE_IN=build/corpus/normalized.json \
///     --dart-define=AVA_CORPUS_OUT=build/corpus \
///     --dart-define=AVA_MODEL_ROOT=path/to/folder-holding-embedding
///
/// Reads stage 1's `normalized.json`, embeds every chunk's text with the same
/// on-device model the app uses for intent classification, and writes
/// `universe.sqlite` (structured tables and embeddings in one file, one
/// transaction) and `corpus.json` (what the build is: `CorpusBuildManifest`).
///
/// - `AVA_CORPUS_OUT`: where to write. Unset: the app's own
///   `<app-support>/universe/` (the old behaviour).
/// - `AVA_MODEL_ROOT`: a folder holding `embedding/`. Unset: the app's data
///   folder, where Voice settings installs it.
/// - The file already there is kept as `universe.previous.sqlite`, and every
///   chunk whose text is unchanged keeps its embedding from it (same model
///   only): a patch that changes a few chunks embeds only those.
///
/// `--profile` builds into `build/windows/x64/runner/Profile`, so the
/// builder never overwrites your Release `ava.exe`. See
/// `docs/lore-corpus-sources.md` for the end-to-end refresh workflow.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_manifest.dart';
import 'package:crypto/crypto.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart' show ImageDraft;
import 'package:ava/game/domain/lore/lore_entities.dart' show EntityKind, SiteMethod;
import 'package:ava/game/domain/lore/measure.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

const _defaultIn = 'tool/lore/out/normalized.json';
const _embedBatchSize = 64;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _BuilderApp());
}

class _BuilderApp extends StatefulWidget {
  const _BuilderApp();

  @override
  State<_BuilderApp> createState() => _BuilderAppState();
}

class _BuilderAppState extends State<_BuilderApp> {
  String _status = 'starting...';

  @override
  void initState() {
    super.initState();
    _run();
  }

  void _log(String message) {
    stderr.writeln('[build_universe_db] $message');
    if (mounted) setState(() => _status = message);
  }

  Future<void> _run() async {
    try {
      await _build(_log);
      _log('done — exiting');
      exit(0);
    } catch (e, st) {
      stderr.writeln('[build_universe_db] FAILED: $e\n$st');
      exit(1);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: const Color(0xFF0B0E14),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _status,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Color(0xFFE7ECF4),
                    fontSize: 15,
                    fontFamily: 'monospace'),
              ),
            ),
          ),
        ),
      );
}

/// One `attributes[]` entry, validated on the way in: the kind and measure
/// must be known names and exactly one of number/text set (throws
/// otherwise) — stage 1's contract, re-checked rather than trusted.
/// One `images` entry, checked the way the ingest checked it (https only)
/// so a hand-edited normalized.json can't slip a bad link in.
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

/// A hash of the files the embedder reads (weights and vocabulary, by
/// content, not name): embeddings are only reused from a build made with the
/// very same model. Nothing else in the folder counts: the app keeps its own
/// command-anchor cache there.
String _modelHash(String modelRoot) {
  final files = OnnxTextEmbedder.modelFiles(modelRoot)!;
  final parts = [for (final f in [files.model, files.vocab]) '${sha256.convert(f.readAsBytesSync())}'];
  return sha256.convert(utf8.encode(parts.join('|'))).toString();
}

/// The previous build's embeddings by [embeddingKey], when it was made with
/// [modelHash] at this many dimensions; empty otherwise (no previous file,
/// another model, another layout). Read-only, whatever its schema.
Map<String, Uint8List> _reusable(String path, String modelHash, void Function(String) log) {
  if (!File(path).existsSync()) return const {};
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    String? meta(String key) {
      final rows = db.select('SELECT value FROM corpus_meta_table WHERE key = ?', [key]);
      return rows.isEmpty ? null : rows.first['value'] as String;
    }

    if (meta('embeddingModel') != modelHash ||
        meta('embeddingDimensions') != '${TextEmbedder.dimensions}') {
      log('previous build used another embedding model: embedding everything');
      return const {};
    }
    return {
      for (final r in db.select('SELECT title, body, embedding FROM lore_chunks'))
        embeddingKey(r['title'] as String, r['body'] as String): r['embedding'] as Uint8List,
    };
  } on SqliteException catch (e) {
    log('previous build unreadable ($e): embedding everything');
    return const {};
  } finally {
    db.close();
  }
}

/// Rows per table of the file just written, for `corpus.json`.
Future<Map<String, int>> _counts(UniverseDatabase db) async {
  final out = <String, int>{};
  for (final t in db.allTables) {
    final row = await db.customSelect('SELECT COUNT(*) AS n FROM ${t.actualTableName}').getSingle();
    out[t.actualTableName] = row.read<int>('n');
  }
  return out;
}

Future<void> _build(void Function(String) log) async {
  const inPath =
      String.fromEnvironment('AVA_LORE_IN', defaultValue: _defaultIn);
  const outArg = String.fromEnvironment('AVA_CORPUS_OUT');
  const modelArg = String.fromEnvironment('AVA_MODEL_ROOT');
  final inFile = File(inPath);
  if (!inFile.existsSync()) {
    throw StateError(
        '$inPath not found — run `dart run tool/lore/fetch_sources.dart` first.');
  }

  final appSupport = (await getApplicationSupportDirectory()).path;
  final modelRoot = modelArg.isEmpty ? appSupport : modelArg;
  if (!OnnxTextEmbedder.isInstalled(modelRoot)) {
    throw StateError(
        'No embedding model at ${OnnxTextEmbedder.modelDir(modelRoot)} — '
        '${modelArg.isEmpty ? 'run the app once and download it from Voice settings first' : 'AVA_MODEL_ROOT must hold an embedding/ folder'}.');
  }

  log('reading $inPath...');
  final json = jsonDecode(inFile.readAsStringSync()) as Map<String, dynamic>;
  if (json['corpusVersion'] != kCorpusVersion) {
    throw StateError('$inPath is corpus v${json['corpusVersion']}, this builder writes '
        'v$kCorpusVersion — rerun `dart run tool/lore/fetch_sources.dart` first.');
  }
  final gameVersion = json['gameVersion'] as String?;
  if (gameVersion == null || gameVersionOf([{'version': gameVersion}]) == null) {
    throw StateError('$inPath has no game version ("$gameVersion"): rerun stage 1, which '
        'reads it from the API.');
  }
  List<Map<String, dynamic>> listOf(String key) =>
      (json[key] as List).cast<Map<String, dynamic>>();

  final dbPath = outArg.isEmpty ? universeDbPath(appSupport) : p.join(outArg, 'universe.sqlite');
  Directory(p.dirname(dbPath)).createSync(recursive: true);
  final dbFile = File(dbPath);
  final previousPath = p.join(p.dirname(dbPath), 'universe.previous.sqlite');
  if (dbFile.existsSync()) {
    final previous = File(previousPath);
    if (previous.existsSync()) previous.deleteSync();
    dbFile.renameSync(previousPath);
  }

  log('hashing the embedding model...');
  final modelHash = _modelHash(modelRoot);
  final reusable = _reusable(previousPath, modelHash, log);

  log('loading embedding model...');
  final embedder = await OnnxTextEmbedder.load(modelRoot);
  final db = UniverseDatabase(NativeDatabase(dbFile));

  try {
    final chunks = listOf('chunks');
    final embeddings = List<Uint8List?>.filled(chunks.length, null);
    final toEmbed = <int>[];
    for (var i = 0; i < chunks.length; i++) {
      final kept = reusable[embeddingKey(chunks[i]['title'] as String, chunks[i]['body'] as String)];
      if (kept != null) {
        embeddings[i] = kept;
      } else {
        toEmbed.add(i);
      }
    }
    log('embedding ${toEmbed.length} of ${chunks.length} chunks '
        '(${chunks.length - toEmbed.length} unchanged, kept from the last build; '
        'batches of $_embedBatchSize)...');
    for (var b = 0; b < toEmbed.length; b += _embedBatchSize) {
      final slice = toEmbed.skip(b).take(_embedBatchSize).toList();
      final texts = [
        for (final i in slice) '${chunks[i]['title']}\n\n${chunks[i]['body']}',
      ];
      final vectors = await embedder.embedBatch(texts);
      for (final (k, v) in vectors.indexed) {
        if (v.length != TextEmbedder.dimensions) {
          throw StateError(
              'Embedder returned ${v.length}-dim vectors, expected '
              '${TextEmbedder.dimensions} — wrong model installed?');
        }
        embeddings[slice[k]] = v.buffer.asUint8List();
      }
      log('  ...${b + slice.length}/${toEmbed.length}');
    }

    log('writing structured tables...');
    await db.batch((batch) {
      batch.insertAll(
        db.manufacturers,
        [
          for (final m in listOf('manufacturers'))
            ManufacturersCompanion.insert(
                id: m['id'] as String, name: m['name'] as String),
        ],
        mode: InsertMode.insertOrReplace,
      );
      batch.insertAll(
        db.items,
        [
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
        ],
        mode: InsertMode.insertOrReplace,
      );
      batch.insertAll(
        db.ships,
        [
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
        ],
        mode: InsertMode.insertOrReplace,
      );
      batch.insertAll(
        db.shipLoadouts,
        [
          for (final l in listOf('shipLoadouts'))
            ShipLoadoutsCompanion.insert(
              shipId: l['shipId'] as String,
              itemId: l['itemId'] as String,
              port: l['port'] as String,
            ),
        ],
        mode: InsertMode.insertOrReplace,
      );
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
      batch.insertAll(
        db.locations,
        [
          for (final l in listOf('locations'))
            LocationsCompanion.insert(
              id: l['id'] as String,
              name: l['name'] as String,
              nameNorm: l['nameNorm'] as String,
              kind: l['kind'] as String,
              parentId: Value(l['parentId'] as String?),
            ),
        ],
        mode: InsertMode.insertOrReplace,
      );
      batch.insertAll(
        db.shops,
        [
          for (final s in listOf('shops'))
            ShopsCompanion.insert(
              id: s['id'] as String,
              name: s['name'] as String,
              locationId: Value(s['locationId'] as String?),
            ),
        ],
        mode: InsertMode.insertOrReplace,
      );
      batch.insertAll(
        db.shopInventory,
        [
          for (final i in listOf('shopInventory'))
            ShopInventoryCompanion.insert(
              shopId: i['shopId'] as String,
              itemId: i['itemId'] as String,
              priceBuy: Value((i['priceBuy'] as num?)?.toDouble()),
              priceSell: Value((i['priceSell'] as num?)?.toDouble()),
              priceRent: Value((i['priceRent'] as num?)?.toDouble()),
            ),
        ],
        mode: InsertMode.insertOrReplace,
      );
      batch.insertAll(
        db.commodities,
        [
          for (final c in listOf('commodities'))
            CommoditiesCompanion.insert(
              id: c['id'] as String,
              name: c['name'] as String,
              nameNorm: c['nameNorm'] as String,
              kind: c['kind'] as String,
            ),
        ],
        mode: InsertMode.insertOrReplace,
      );
      batch.insertAll(
        db.entityAttributes,
        [
          for (final a in listOf('attributes'))
            _attributeRow(a),
        ],
      );
      batch.insertAll(
        db.entityImages,
        [for (final i in listOf('images')) _imageRow(i)],
      );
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
      batch.insertAll(
        db.mineableSites,
        [
          for (final m in listOf('mineableSites'))
            MineableSitesCompanion.insert(
              commodityId: m['commodityId'] as String,
              locationId: m['locationId'] as String,
              method: SiteMethod.values.byName(m['method'] as String).name,
              yieldPercent: Value((m['yieldPercent'] as num?)?.toDouble()),
              note: m['note'] as String,
            ),
        ],
      );
      batch.insertAll(
        db.loreChunks,
        [
          for (var i = 0; i < chunks.length; i++)
            LoreChunksCompanion.insert(
              kind: chunks[i]['kind'] as String,
              entityRef: Value(chunks[i]['entityRef'] as String?),
              title: chunks[i]['title'] as String,
              body: chunks[i]['body'] as String,
              sourceRef: chunks[i]['sourceRef'] as String,
              license: chunks[i]['license'] as String,
              embedding: embeddings[i]!,
            ),
        ],
      );
      batch.insertAll(
        db.corpusMetaTable,
        [
          CorpusMetaTableCompanion.insert(
              key: 'corpusVersion', value: '$kCorpusVersion'),
          CorpusMetaTableCompanion.insert(
              key: 'gameVersion', value: gameVersion),
          CorpusMetaTableCompanion.insert(
              key: 'embeddingModel', value: modelHash),
          CorpusMetaTableCompanion.insert(
              key: 'sourceBuiltAt', value: json['builtAt'] as String),
          CorpusMetaTableCompanion.insert(
              key: 'dbBuiltAt', value: DateTime.now().toUtc().toIso8601String()),
          CorpusMetaTableCompanion.insert(
              key: 'attribution', value: kScWikiAttribution),
          CorpusMetaTableCompanion.insert(
              key: 'attributionMining', value: kStrataAttribution),
          CorpusMetaTableCompanion.insert(
              key: 'imageAttribution', value: kImageAttribution),
          CorpusMetaTableCompanion.insert(key: 'byteOrder', value: 'LE'),
          CorpusMetaTableCompanion.insert(
              key: 'embeddingDimensions', value: '${TextEmbedder.dimensions}'),
          CorpusMetaTableCompanion.insert(
              key: 'chunkCount', value: '${chunks.length}'),
        ],
        mode: InsertMode.insertOrReplace,
      );
    });

    log('vacuuming...');
    await db.customStatement('VACUUM');
    final counts = await _counts(db);
    await db.close();

    final bytes = dbFile.readAsBytesSync();
    final manifest = CorpusBuildManifest(
      corpusVersion: kCorpusVersion,
      schemaVersion: UniverseDatabase.kSchemaVersion,
      gameVersion: gameVersion,
      sourceBuiltAt: DateTime.parse(json['builtAt'] as String),
      dbBuiltAt: DateTime.now().toUtc(),
      embeddingModel: modelHash,
      counts: counts,
      bytes: bytes.length,
      sha256: sha256.convert(bytes).toString(),
      chunksEmbedded: toEmbed.length,
      chunksReused: chunks.length - toEmbed.length,
    );
    final manifestFile = File(p.join(p.dirname(dbPath), 'corpus.json'));
    final previousManifest = File(p.join(p.dirname(dbPath), 'corpus.previous.json'));
    if (manifestFile.existsSync()) {
      if (previousManifest.existsSync()) previousManifest.deleteSync();
      manifestFile.renameSync(previousManifest.path);
    }
    manifestFile.writeAsStringSync(manifest.encode());

    log('wrote $dbPath (game ${manifest.gameVersion}, ${chunks.length} chunks, '
        '${listOf('items').length} items, ${listOf('ships').length} ships, '
        '${listOf('ports').length} ports, '
        '${listOf('attributes').length} attributes, '
        '${listOf('images').length} image links, '
        '${listOf('blueprints').length} blueprints, ${listOf('blueprintDrops').length} blueprint drops, '
        '${listOf('commodities').length} commodities) and ${manifestFile.path}');
    // Writing into the app's own folder (no AVA_CORPUS_OUT): no previous
    // copy left behind there.
    if (outArg.isEmpty && File(previousPath).existsSync()) File(previousPath).deleteSync();
  } finally {
    await embedder.dispose();
    await db.close();
  }
}
