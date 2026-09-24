import 'dart:math' show sqrt;
import 'dart:typed_data';

import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Deterministic stand-in for [OnnxTextEmbedder]: one dimension per keyword,
/// set to 1.0 when that keyword appears in the text, then L2-normalized —
/// close enough to real cosine behaviour to exercise `topK` without an ONNX
/// model in a unit test.
class FakeTextEmbedder implements TextEmbedder {
  static const _vocab = [
    'laser', 'repeater', 'panther', 'gladius', 'fighter', 'quantainium', 'mining',
  ];

  @override
  Future<Float32List> embed(String text) async {
    final norm = text.toLowerCase();
    final v = Float32List(TextEmbedder.dimensions);
    for (var i = 0; i < _vocab.length; i++) {
      if (norm.contains(_vocab[i])) v[i] = 1.0;
    }
    var sumSq = 0.0;
    for (final x in v) {
      sumSq += x * x;
    }
    if (sumSq == 0) return v;
    final norm2 = sqrt(sumSq);
    for (var i = 0; i < v.length; i++) {
      v[i] /= norm2;
    }
    return v;
  }

  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async => [
        for (final t in texts) await embed(t),
      ];

  @override
  Future<void> dispose() async {}
}

void main() {
  late UniverseDatabase db;
  late DriftLoreRepository repo;
  late FakeTextEmbedder embedder;

  setUp(() async {
    db = UniverseDatabase(NativeDatabase.memory());
    embedder = FakeTextEmbedder();

    await db.into(db.manufacturers).insert(
        ManufacturersCompanion.insert(id: 'klwe', name: 'Klaus & Werner'));

    const family = 'KLWE:WeaponGun:LaserRepeater';
    final sizes = [1, 2, 3, 4];
    for (final size in sizes) {
      await db.into(db.items).insert(ItemsCompanion.insert(
            id: 'klwe_laserrepeater_s$size',
            name: 'Repeater S$size',
            nameNorm: 'repeater s$size',
            family: family,
            kind: ItemKind.weaponGun.name,
            type: 'LaserRepeater',
            manufacturerId: const Value('klwe'),
            size: Value(size),
            grade: const Value('1'),
            description: 'A size $size laser repeater.',
            specsJson: size == 3
                ? '{"mass":192,"rpm":750,"range":2703,"rarity":"Rare"}'
                : '{}',
          ));
    }

    await db.into(db.ships).insert(ShipsCompanion.insert(
          id: 'aegs_gladius',
          name: 'Gladius',
          nameNorm: 'gladius',
          role: 'Light Fighter',
          description: 'A fast, agile fighter.',
          hardpointSummary: '2x S3 weapon',
          specsJson: '{"speed_scm":226,"speed_max":1193,"shield_hp":6336,'
              '"health":6110,"quantum_speed":161410900,'
              '"emission_ir":8711,"emission_em_idle":22078,'
              '"emission_em_max":40520,"cross_section_length":6923,'
              '"cross_section_width":1731,"cross_section_height":8654}',
        ));
    await db.into(db.shipLoadouts).insert(ShipLoadoutsCompanion.insert(
          shipId: 'aegs_gladius',
          itemId: 'klwe_laserrepeater_s3',
          port: 'hardpoint_weapon_left',
        ));
    await db.into(db.shipLoadouts).insert(ShipLoadoutsCompanion.insert(
          shipId: 'aegs_gladius',
          itemId: 'klwe_laserrepeater_s3',
          port: 'hardpoint_weapon_right',
        ));

    await db.into(db.locations).insert(LocationsCompanion.insert(
          id: 'stanton', name: 'Stanton', nameNorm: 'stanton', kind: 'system',
        ));
    await db.into(db.locations).insert(LocationsCompanion.insert(
          id: 'stanton-levski',
          name: 'Levski',
          nameNorm: 'levski',
          kind: 'city',
          parentId: const Value('stanton'),
        ));
    await db.into(db.shops).insert(ShopsCompanion.insert(
          id: 'dumpers_depot',
          name: "Dumper's Depot",
          locationId: const Value('stanton-levski'),
        ));
    await db.into(db.shopInventory).insert(ShopInventoryCompanion.insert(
          shopId: 'dumpers_depot',
          itemId: 'klwe_laserrepeater_s3',
          priceBuy: const Value(1500.0),
        ));

    await db.into(db.commodities).insert(CommoditiesCompanion.insert(
          id: 'quantainium', name: 'Quantainium', nameNorm: 'quantainium', kind: 'mineral',
          specsJson: '{"mining_instability":80.0,"mining_resistance":0.6,'
              '"scanner_signal":5120.0}',
        ));
    await db.into(db.mineableSites).insert(MineableSitesCompanion.insert(
          commodityId: 'quantainium',
          locationId: 'stanton-levski',
          note: 'Unstable — extract and refine quickly.',
        ));

    Future<void> insertChunk(String kind, String entityRef, String title, String body) async {
      final v = await embedder.embed('$title\n\n$body');
      await db.into(db.loreChunks).insert(LoreChunksCompanion.insert(
            kind: kind,
            entityRef: Value(entityRef),
            title: title,
            body: body,
            sourceRef: 'game-data',
            license: 'game-data',
            embedding: v.buffer.asUint8List(),
          ));
    }

    for (final size in sizes) {
      await insertChunk('item', 'klwe_laserrepeater_s$size', 'Repeater S$size',
          'Repeater S$size. Laser repeater, size $size, by Klaus & Werner.');
    }
    await insertChunk('ship', 'aegs_gladius', 'Gladius',
        'Gladius. Light fighter by Aegis Dynamics.');
    await insertChunk('commodity', 'quantainium', 'Quantainium',
        'Quantainium. Volatile mining commodity found in Stanton.');

    repo = DriftLoreRepository(db, embedder: embedder);
    await repo.warmUp();
  });

  tearDown(() => db.close());

  test('warmUp lets resolveEntities find a family alias', () {
    final hits = repo.resolveEntities('where do i buy a laser repeater');
    expect(hits, isNotEmpty);
    expect(hits.first.family, 'WeaponGun:LaserRepeater');
  });

  test('a family hit retrieves every size as a candidate, flags size missing', () async {
    final hit = repo.resolveEntities('where do i buy a laser repeater').first;
    final frame = QuestionFrame(
      rawText: 'where do i buy a laser repeater',
      kind: QuestionKind.howToGet,
      entityHits: [hit],
    );

    final ctx = await repo.retrieve(frame);

    expect(ctx.candidates, hasLength(4));
    expect(ctx.missingFacets, contains(Facet.size));
    expect(ctx.missingFacets, isNot(contains(Facet.grade)));
  });

  test('howToGet joins listings and stockOnShips for the matching item', () async {
    final hit = repo.resolveEntities('where do i buy a laser repeater').first;
    final frame = QuestionFrame(
      rawText: 'where do i buy a laser repeater',
      kind: QuestionKind.howToGet,
      entityHits: [hit],
    );

    final ctx = await repo.retrieve(frame);

    expect(ctx.listings, hasLength(1));
    expect(ctx.listings.single.shopName, "Dumper's Depot");
    expect(ctx.listings.single.priceBuy, 1500);
    expect(ctx.listings.single.locationChain, ['Levski', 'Stanton']);
    expect(ctx.stockOnShips, contains('Gladius'));
  });

  test('howToGet on a commodity also checks mine sites, not just listings — '
      'a raw ore has no shop listing in this data model', () async {
    final hit = repo.resolveEntities('quantainium').first;
    final frame = QuestionFrame(
      rawText: 'where to find quantainium',
      kind: QuestionKind.howToGet,
      entityHits: [hit],
    );

    final ctx = await repo.retrieve(frame);

    expect(ctx.listings, isEmpty);
    expect(ctx.mineSites, hasLength(1));
    expect(ctx.mineSites.single.note, contains('Unstable'));
  });

  test('a size slot narrows candidates to one, clearing missingFacets', () async {
    final hit = repo.resolveEntities('where do i buy a laser repeater').first;
    final frame = QuestionFrame(
      rawText: 'where do i buy a size 3 laser repeater',
      kind: QuestionKind.howToGet,
      entityHits: [hit],
      slots: const {Facet.size: '3'},
    );

    final ctx = await repo.retrieve(frame);

    expect(ctx.candidates, hasLength(1));
    expect(ctx.candidates.single.ref.id, 'klwe_laserrepeater_s3');
    expect(ctx.missingFacets, isEmpty);
  });

  test('whereToMine joins mine sites for a commodity', () async {
    final hit = repo.resolveEntities('where can i mine quantainium').first;
    final frame = QuestionFrame(
      rawText: 'where can i mine quantainium',
      kind: QuestionKind.whereToMine,
      entityHits: [hit],
    );

    final ctx = await repo.retrieve(frame);

    expect(ctx.candidates.single.ref.kind, EntityKind.commodity);
    expect(ctx.mineSites, hasLength(1));
    expect(ctx.mineSites.single.note, contains('Unstable'));
    expect(ctx.mineSites.single.locationChain, ['Levski', 'Stanton']);
  });

  test('a commodity candidate carries scanner signal/instability/resistance '
      'from specsJson (Strata mining data)', () async {
    final hit = repo.resolveEntities('quantainium').first;
    final frame = QuestionFrame(
      rawText: "what's the scanner signature of quantainium",
      kind: QuestionKind.stats,
      entityHits: [hit],
    );

    final ctx = await repo.retrieve(frame);

    final facts = ctx.candidates.single.facts;
    expect(facts['scanner signal'], '5120');
    expect(facts['mining instability'], '80.0');
    expect(facts['mining resistance'], '0.6');
  });

  test('an addressed ship pulls its loadout into candidate facts', () async {
    final frame = const QuestionFrame(
      rawText: "what's your loadout",
      kind: QuestionKind.loadout,
      addressedShipId: 'aegs_gladius',
    );

    final ctx = await repo.retrieve(frame);

    expect(ctx.candidates.single.ref.id, 'aegs_gladius');
    // Grouped, not one line per port — 2 identical mounts become "2x Name
    // (Manufacturer)", not two separate "port: Name" entries.
    expect(ctx.candidates.single.facts['loadout'],
        '2x Repeater S3 (Klaus & Werner)');
  });

  test('a ship candidate carries radar signature/cross-section from '
      'specsJson', () async {
    final frame = const QuestionFrame(
      rawText: "what's your loadout",
      kind: QuestionKind.loadout,
      addressedShipId: 'aegs_gladius',
    );

    final ctx = await repo.retrieve(frame);

    final facts = ctx.candidates.single.facts;
    expect(facts['radar signature'], 'IR 8711, EM 22078-40520');
    expect(facts['radar cross-section'], '6923x1731x8654');
    expect(facts['speed'], '1193 m/s max, 226 cruise');
    expect(facts['shield'], '6336 HP');
    expect(facts['hull health'], '6110 HP');
    expect(facts['quantum speed'], '161410900 m/s');
  });

  test('an item candidate carries mass/rate of fire/range/rarity from '
      'specsJson', () async {
    final hit = repo.resolveEntities('repeater s3').first;
    final frame = QuestionFrame(
      rawText: 'what is the repeater s3',
      kind: QuestionKind.describe,
      entityHits: [hit],
    );

    final ctx = await repo.retrieve(frame);

    final facts = ctx.candidates.single.facts;
    expect(facts['mass'], '192 kg');
    expect(facts['rate of fire'], '750 rpm');
    expect(facts['range'], '2703 m');
    expect(facts['rarity'], 'Rare');
    // The weapon line from the family, far better in an answer than "gun".
    expect(facts['class'], 'laser repeater');
  });

  test('retrieves where-to-get data however the question was phrased — '
      '"where iron is located" classified as describe still gets mine sites',
      () async {
    final hit = repo.resolveEntities('quantainium').first;
    final frame = QuestionFrame(
      rawText: 'where quantainium is located',
      kind: QuestionKind.describe,
      entityHits: [hit],
    );

    final ctx = await repo.retrieve(frame);

    expect(ctx.mineSites, hasLength(1));
  });

  test('passages retrieval boosts a chunk matching the raw question text',
      () async {
    final hit = repo.resolveEntities('tell me about the gladius').first;
    final frame = QuestionFrame(
      rawText: 'tell me about the gladius fighter',
      kind: QuestionKind.describe,
      entityHits: [hit],
    );

    final ctx = await repo.retrieve(frame);

    expect(ctx.passages, isNotEmpty);
    expect(ctx.passages.first.title, 'Gladius');
  });
}
