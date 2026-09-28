/// Stage 2 of the lore corpus builder — a Flutter entrypoint, not `dart run`,
/// because `flutter_onnxruntime` is a platform-channel plugin that only works
/// inside a running Flutter engine (stage 1, `fetch_sources.dart`, stays pure
/// Dart for the same reason it can't load this).
///
///   flutter run -d windows --release -t tool/lore/build_universe_db.dart
///   flutter run -d windows --release -t tool/lore/build_universe_db.dart --dart-define=AVA_LORE_IN=tool/lore/out/normalized.json
///
/// Reads stage 1's `normalized.json`, embeds every chunk's text with the same
/// on-device model the app uses for intent classification, and writes
/// `<app-support>/universe/universe.sqlite` — structured tables and
/// embeddings in the same file, one transaction. See
/// `docs/lore-corpus-sources.md` for the end-to-end refresh workflow.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/lore/ingest/corpus_manifest.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart' show ImageDraft;
import 'package:ava/game/domain/lore/lore_entities.dart' show EntityKind, SiteMethod;
import 'package:ava/game/domain/lore/measure.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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

Future<void> _build(void Function(String) log) async {
  const inPath =
      String.fromEnvironment('AVA_LORE_IN', defaultValue: _defaultIn);
  final inFile = File(inPath);
  if (!inFile.existsSync()) {
    throw StateError(
        '$inPath not found — run `dart run tool/lore/fetch_sources.dart` first.');
  }

  final appSupport = (await getApplicationSupportDirectory()).path;
  if (!OnnxTextEmbedder.isInstalled(appSupport)) {
    throw StateError(
        'No embedding model at ${OnnxTextEmbedder.modelDir(appSupport)} — '
        'run the app once and download it from Voice settings first.');
  }

  log('reading $inPath...');
  final json = jsonDecode(inFile.readAsStringSync()) as Map<String, dynamic>;
  if (json['corpusVersion'] != kCorpusVersion) {
    throw StateError('$inPath is corpus v${json['corpusVersion']}, this builder writes '
        'v$kCorpusVersion — rerun `dart run tool/lore/fetch_sources.dart` first.');
  }
  List<Map<String, dynamic>> listOf(String key) =>
      (json[key] as List).cast<Map<String, dynamic>>();

  log('loading embedding model...');
  final embedder = await OnnxTextEmbedder.load(appSupport);

  final dbPath = universeDbPath(appSupport);
  Directory(p.dirname(dbPath)).createSync(recursive: true);
  final dbFile = File(dbPath);
  if (dbFile.existsSync()) dbFile.deleteSync();
  final db = UniverseDatabase(NativeDatabase(dbFile));

  try {
    final chunks = listOf('chunks');
    log('embedding ${chunks.length} chunks (batches of $_embedBatchSize)...');
    final embeddings = <Uint8List>[];
    for (var i = 0; i < chunks.length; i += _embedBatchSize) {
      final slice = chunks.skip(i).take(_embedBatchSize);
      final texts = [
        for (final c in slice) '${c['title']}\n\n${c['body']}',
      ];
      final vectors = await embedder.embedBatch(texts);
      for (final v in vectors) {
        if (v.length != TextEmbedder.dimensions) {
          throw StateError(
              'Embedder returned ${v.length}-dim vectors, expected '
              '${TextEmbedder.dimensions} — wrong model installed?');
        }
        embeddings.add(v.buffer.asUint8List());
      }
      log('  ...${embeddings.length}/${chunks.length}');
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
              embedding: embeddings[i],
            ),
        ],
      );
      batch.insertAll(
        db.corpusMetaTable,
        [
          CorpusMetaTableCompanion.insert(
              key: 'corpusVersion', value: '$kCorpusVersion'),
          CorpusMetaTableCompanion.insert(
              key: 'gameVersion', value: kGameVersion),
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

    log('wrote $dbPath (${chunks.length} chunks, '
        '${listOf('items').length} items, ${listOf('ships').length} ships, '
        '${listOf('ports').length} ports, '
        '${listOf('attributes').length} attributes, '
        '${listOf('images').length} image links, '
        '${listOf('blueprints').length} blueprints, ${listOf('blueprintDrops').length} blueprint drops, '
        '${listOf('commodities').length} commodities)');
  } finally {
    await embedder.dispose();
    await db.close();
  }
}
