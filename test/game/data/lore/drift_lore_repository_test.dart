import 'dart:math' show sqrt;
import 'dart:typed_data';

import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/universe_fixtures.dart';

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
          ));
    }
    await putMeasures(db, EntityKind.item, 'klwe_laserrepeater_s3', {
      Measure.mass: 192,
      Measure.rateOfFire: 750,
      Measure.range: 2703,
      Measure.rarity: 'Rare',
    });

    await db.into(db.ships).insert(ShipsCompanion.insert(
          id: 'aegs_gladius',
          name: 'Gladius',
          nameNorm: 'gladius',
          role: 'Light Fighter',
          description: 'A fast, agile fighter.',
          hardpointSummary: '2x S3 weapon',
        ));
    await putMeasures(db, EntityKind.ship, 'aegs_gladius', {
      Measure.speedScm: 226,
      Measure.speedMax: 1193,
      Measure.shieldHp: 6336,
      Measure.hullHp: 6110,
      Measure.quantumSpeed: 161410900,
      Measure.emissionIr: 8711,
      Measure.emissionEmIdle: 22078,
      Measure.emissionEmMax: 40520,
      Measure.crossSectionLength: 6923,
      Measure.crossSectionWidth: 1731,
      Measure.crossSectionHeight: 8654,
    });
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
        ));
    await putMeasures(db, EntityKind.commodity, 'quantainium', {
      Measure.miningInstability: 80.0,
      Measure.miningResistance: 0.6,
      Measure.scannerSignal: 5120.0,
    });
    await db.into(db.mineableSites).insert(MineableSitesCompanion.insert(
          commodityId: 'quantainium',
          locationId: 'stanton-levski',
          method: 'ship',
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
    expect(ctx.listings.single.path.names, ['Levski', 'Stanton']);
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
    expect(ctx.mineSites.single.path.names, ['Levski', 'Stanton']);
  });

  test('a commodity candidate carries scanner signal/instability/resistance '
      'from its stored measures (Strata mining data)', () async {
    final hit = repo.resolveEntities('quantainium').first;
    final frame = QuestionFrame(
      rawText: "what's the scanner signature of quantainium",
      kind: QuestionKind.stats,
      entityHits: [hit],
    );

    final ctx = await repo.retrieve(frame);

    final facts = ctx.candidates.single.facts;
    expect(facts['scanner signal'], '5,120');
    // A whole number prints without ".0".
    expect(facts['mining instability'], '80');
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
    // Grouped, not one line per port — 2 identical mounts become "2 Name",
    // not two separate "port: Name" entries; a code-ending name isn't
    // pluralized ("Repeater S3s").
    expect(ctx.candidates.single.facts['loadout'], '2 Repeater S3');
  });

  test('a loadout reads as a short list: guns by name, missiles as totals on '
      'their racks, components by name and what they are', () async {
    Future<void> item(String id, String name, ItemKind kind) =>
        db.into(db.items).insert(ItemsCompanion.insert(
            id: id, name: name, nameNorm: name.toLowerCase(), family: 'X:$id:Generic',
            kind: kind.name, type: kind.name, description: ''));
    await item('gatling', 'Mantis GT-220 Gatling', ItemKind.weaponGun);
    await item('missile', 'Ignite II Missile', ItemKind.missile);
    await item('rack', 'MSD-322 Missile Rack', ItemKind.missileRack);
    await item('pp', 'Regulus', ItemKind.powerPlant);
    await item('shield', 'AllStop', ItemKind.shield);
    for (final (itemId, port) in [
      ('gatling', 'nose'),
      ('missile', 'm1'),
      ('missile', 'm2'),
      ('rack', 'r1'),
      ('pp', 'power'),
      ('shield', 's1'),
      ('shield', 's2'),
    ]) {
      await db.into(db.shipLoadouts).insert(
          ShipLoadoutsCompanion.insert(shipId: 'aegs_gladius', itemId: itemId, port: port));
    }
    const frame = QuestionFrame(
      rawText: "what's your loadout",
      kind: QuestionKind.loadout,
      addressedShipId: 'aegs_gladius',
    );

    final ctx = await repo.retrieve(frame);

    expect(
        ctx.candidates.single.facts['loadout'],
        '2 Repeater S3, a Mantis GT-220 Gatling, 2 missiles on 1 rack, '
        '2 AllStop shields and a Regulus power plant');
  });

  test('a ship candidate carries radar signature/cross-section from '
      'its stored measures', () async {
    final frame = const QuestionFrame(
      rawText: "what's your loadout",
      kind: QuestionKind.loadout,
      addressedShipId: 'aegs_gladius',
    );

    final ctx = await repo.retrieve(frame);

    final facts = ctx.candidates.single.facts;
    expect(facts['radar signature'], 'IR 8,711, EM 22,078-40,520');
    expect(facts['radar cross-section'], '6,923x1,731x8,654');
    expect(facts['speed'], '1,193 m/s max, 226 cruise');
    expect(facts['shield'], '6,336 HP');
    expect(facts['hull health'], '6,110 HP');
    expect(facts['quantum speed'], '161,410,900 m/s');
  });

  test('an item candidate carries mass/rate of fire/range/rarity from '
      'its stored measures', () async {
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
    expect(facts['range'], '2,703 m');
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

  test('crew and cargo come from the stored measures, cargo only when the '
      'ship carries any', () async {
    await putMeasures(db, EntityKind.ship, 'aegs_gladius',
        {Measure.crewMin: 1, Measure.crewMax: 2, Measure.cargoScu: 0});
    const frame = QuestionFrame(
      rawText: 'how many crew',
      kind: QuestionKind.stats,
      addressedShipId: 'aegs_gladius',
    );

    final facts = (await repo.retrieve(frame)).candidates.single.facts;

    expect(facts['crew'], '1-2');
    expect(facts.containsKey('cargo'), isFalse);
  });

  test('a loadout naming an item the corpus lacks fails loud — the build-time '
      'integrity check guarantees it never happens in a real corpus', () async {
    await db.into(db.shipLoadouts).insert(ShipLoadoutsCompanion.insert(
          shipId: 'aegs_gladius',
          itemId: 'QDRV_WETK_S04_Idris_TEMP',
          port: 'hardpoint_quantum_drive',
        ));
    const frame = QuestionFrame(
      rawText: "what's your loadout",
      kind: QuestionKind.loadout,
      addressedShipId: 'aegs_gladius',
    );

    expect(repo.retrieve(frame), throwsStateError);
  });

  test('an attribute row naming an unknown measure fails loud', () async {
    await db.into(db.entityAttributes).insert(EntityAttributesCompanion.insert(
          entityKind: 'ship',
          entityId: 'aegs_gladius',
          measure: 'warpFactor',
          numValue: const Value(9),
        ));

    expect(db.attributesOf(EntityKind.ship, ['aegs_gladius']), throwsArgumentError);
  });

  group('rankings', () {
    Future<void> ship(String id, String name, String role, Map<Measure, Object> stats) async {
      await db.into(db.ships).insert(ShipsCompanion.insert(
          id: id, name: name, nameNorm: name.toLowerCase(), role: role,
          description: '', hardpointSummary: ''));
      await putMeasures(db, EntityKind.ship, id, stats);
    }

    Future<DriftLoreRepository> withFleet() async {
      await ship('anvl_arrow', 'Arrow', 'Light Fighter', {Measure.speedMax: 1236});
      await ship('rsi_aurora', 'Aurora MR', 'Starter / Light Fighter', {Measure.speedMax: 1140});
      await ship('aegs_vanguard', 'Vanguard', 'Heavy Fighter', {Measure.speedMax: 1100});
      await ship('misc_hull_c', 'Hull C', 'Heavy Freight',
          {Measure.speedMax: 900, Measure.cargoScu: 4608});
      await ship('tmbl_cyclone', 'Cyclone', 'Ground', {Measure.speedMax: 0});
      final fresh = DriftLoreRepository(db, embedder: embedder);
      await fresh.warmUp();
      return fresh;
    }

    QuestionFrame ranked(LoreAttribute a, RankOrder order, String scope,
            {List<EntityHit> hits = const [], Map<Facet, String> slots = const {}}) =>
        QuestionFrame(
          rawText: 'q',
          kind: QuestionKind.describe,
          entityHits: hits,
          slots: slots,
          ranking: Ranking(a, order, word: 'x', scopeWords: scope),
        );

    test('a role scope ranks just that role, a compound role counts, best first', () async {
      final repo = await withFleet();
      final ctx = await repo.retrieve(ranked(LoreAttribute.speed, RankOrder.highest, 'light fighter'));

      expect(ctx.candidates.map((c) => c.ref.name), ['Arrow', 'Gladius', 'Aurora MR']);
      expect(ctx.candidates.first.rankValue, '1,236 m/s');
      expect(ctx.rankScope, 'light fighters');
      expect(ctx.missingFacets, isEmpty);
    });

    test('a bare head noun covers every role ending in it', () async {
      final repo = await withFleet();
      final ctx = await repo.retrieve(ranked(LoreAttribute.speed, RankOrder.lowest, 'fighter'));

      expect(ctx.candidates.map((c) => c.ref.name), ['Vanguard', 'Aurora MR', 'Gladius']);
      expect(ctx.rankScope, 'fighters');
    });

    test('"ship" ranks every ship; a lowest-first ranking skips zero values', () async {
      final repo = await withFleet();
      final ctx = await repo.retrieve(ranked(LoreAttribute.speed, RankOrder.lowest, 'ship'));

      expect(ctx.candidates.first.ref.name, 'Hull C', reason: 'the 0 m/s ground vehicle is out');
      expect(ctx.rankScope, 'ships');
    });

    test('a family hit plus a size slot scopes to that size of the family', () async {
      final hit = repo.resolveEntities('laser repeater').first;
      final ctx = await repo.retrieve(ranked(LoreAttribute.mass, RankOrder.highest, '',
          hits: [hit], slots: const {Facet.size: '3'}));

      expect(ctx.candidates.single.ref.id, 'klwe_laserrepeater_s3');
      expect(ctx.candidates.single.rankValue, '192 kg');
      expect(ctx.rankScope, 'size 3 laser repeaters');
    });

    test('a scope with no data for the measure ranks nothing', () async {
      final repo = await withFleet();
      final ctx = await repo.retrieve(ranked(LoreAttribute.mass, RankOrder.highest, 'ship'));

      expect(ctx.candidates, isEmpty);
      expect(ctx.rankScope, 'ships');
    });

    test('a sell-price ranking sorts on the sell side, one entry per place', () async {
      await db.into(db.shops).insert(ShopsCompanion.insert(
          id: 'levski_admin', name: 'Admin - Levski', locationId: const Value('stanton-levski')));
      await db.into(db.shops).insert(
          ShopsCompanion.insert(id: 'stanton_depot', name: 'Stanton Depot', locationId: const Value('stanton')));
      for (final (shop, sell) in [
        ('dumpers_depot', 700.0),
        ('levski_admin', 650.0),
        ('stanton_depot', 900.0),
      ]) {
        await db.into(db.shopInventory).insert(ShopInventoryCompanion.insert(
            shopId: shop, itemId: 'quantainium', priceSell: Value(sell)));
      }
      final hit = repo.resolveEntities('quantainium').first;
      final frame = QuestionFrame(
        rawText: 'where can i sell quantainium for the most',
        kind: QuestionKind.describe,
        entityHits: [hit],
        ranking: const Ranking(LoreAttribute.price, RankOrder.highest,
            word: 'most', side: PriceSide.sell),
      );

      final ctx = await repo.retrieve(frame);

      expect(ctx.listings.map((l) => l.priceSell), [900, 700],
          reason: 'Levski keeps only its better terminal');
    });
  });

  group('blueprints', () {
    Future<DriftLoreRepository> seedBlueprints() async {
      Future<void> blueprint(String id, String name, {String? item, bool byDefault = false}) =>
          db.into(db.blueprints).insert(BlueprintsCompanion.insert(
                id: id,
                name: name,
                nameNorm: name.toLowerCase(),
                outputItemId: Value(item),
                outputType: item == null ? 'FPS Weapon' : 'Weapon Gun',
                craftSeconds: const Value(150),
                defaultAvailable: byDefault,
              ));
      await blueprint('bp-rep3', 'Repeater S3', item: 'klwe_laserrepeater_s3');
      await blueprint('bp-kill', 'Killshot Rifle');
      await blueprint('bp-start', 'Starter Pistol', byDefault: true);
      await db.into(db.blueprintIngredients).insert(BlueprintIngredientsCompanion.insert(
          blueprintId: 'bp-kill', name: 'Iron', kind: 'resource', quantityScu: const Value(0.06)));
      for (final (id, title, illegal) in [
        ('m1', 'A Challenging Contract', true),
        ('m2', 'Clear the Outpost', false),
      ]) {
        await db.into(db.missions).insert(MissionsCompanion.insert(
            id: id, title: title, giver: const Value('Vaughn'), illegal: illegal));
      }
      await db.into(db.blueprintDrops).insert(BlueprintDropsCompanion.insert(
          blueprintId: 'bp-kill', missionId: 'm2', poolId: 'p2', dropChance: 0.4, poolSize: 3));
      await db.into(db.blueprintDrops).insert(BlueprintDropsCompanion.insert(
          blueprintId: 'bp-kill', missionId: 'm1', poolId: 'p1', dropChance: 1, poolSize: 12));
      final r = DriftLoreRepository(db, embedder: embedder);
      await r.warmUp();
      return r;
    }

    test('a blueprint for an item nobody sells stands alone as a name', () async {
      final r = await seedBlueprints();
      final hit = r.resolveEntities('where do i get the killshot rifle blueprint').first;
      expect((hit.ref.kind, hit.ref.id), (EntityKind.blueprint, 'bp-kill'));
      // One for an item the corpus has is that item, not a second name.
      expect(r.resolveEntities('repeater s3 blueprint').first.ref.kind, EntityKind.item);
    });

    test('a named blueprint: its drops best chance first, with ingredients', () async {
      final r = await seedBlueprints();
      final hit = r.resolveEntities('killshot rifle').first;
      final ctx = await r.retrieve(QuestionFrame(
          rawText: 'where do i get the killshot rifle blueprint',
          kind: QuestionKind.describe,
          entityHits: [hit],
          attributes: const {LoreAttribute.blueprint}));

      expect(ctx.candidates.single.ref.kind, EntityKind.blueprint);
      final b = ctx.blueprints.single;
      expect(b.drops.map((d) => (d.missionTitle, d.dropChance)),
          [('A Challenging Contract', 1.0), ('Clear the Outpost', 0.4)]);
      expect(b.ingredients.single.quantityScu, 0.06);
    });

    test("an item's blueprint comes with the item, whatever was asked", () async {
      final r = await seedBlueprints();
      final hit = r.resolveEntities('repeater s3').first;
      final ctx = await r.retrieve(QuestionFrame(
          rawText: 'how heavy is the repeater s3', kind: QuestionKind.stats, entityHits: [hit]));
      expect(ctx.blueprints.map((b) => b.id), ['bp-rep3']);
    });

    test('a blueprint question naming none gets the counts', () async {
      final r = await seedBlueprints();
      final ctx = await r.retrieve(const QuestionFrame(
          rawText: 'what are my blueprints',
          kind: QuestionKind.describe,
          attributes: {LoreAttribute.blueprint}));
      expect(ctx.blueprintOverview?.total, 3);
      expect(ctx.blueprintOverview?.defaultCount, 1);
      expect(ctx.isEmpty, isFalse);
    });
  });

  group('a passage that answers a question naming nothing', () {
    Future<DriftLoreRepository> withProse() async {
      for (final (title, body) in [
        ('Code Blue Apparel', 'A workwear brand, famous among mining crews.'),
        ('Panther Legends', 'Stories pilots tell about the panther.'),
      ]) {
        final v = await embedder.embed('$title\n\n$body');
        await db.into(db.loreChunks).insert(LoreChunksCompanion.insert(
              kind: 'prose',
              title: title,
              body: body,
              sourceRef: 'galactapedia:x',
              license: 'cig-text',
              embedding: v.buffer.asUint8List(),
            ));
      }
      final r = DriftLoreRepository(db, embedder: embedder);
      await r.warmUp();
      return r;
    }

    test('must be about it: a close lookalike is dropped, a named one kept', () async {
      final r = await withProse();
      final lookalike = await r.retrieve(const QuestionFrame(
          rawText: 'what are my mining blueprints', kind: QuestionKind.describe));
      expect(lookalike.passages.map((p) => p.title), isNot(contains('Code Blue Apparel')));

      final named = await r.retrieve(const QuestionFrame(
          rawText: 'tell me about the panther legends', kind: QuestionKind.describe));
      expect(named.passages.map((p) => p.title), contains('Panther Legends'));
    });

    test('with a named subject, passages are context and stay', () async {
      final r = await withProse();
      final hit = r.resolveEntities('tell me about the gladius').first;
      final ctx = await r.retrieve(QuestionFrame(
          rawText: 'tell me about the gladius fighter',
          kind: QuestionKind.describe,
          entityHits: [hit]));
      expect(ctx.passages.first.title, 'Gladius');
    });
  });

  group('an article named in full, with a place inside its title', () {
    Future<DriftLoreRepository> withArticles() async {
      for (final (title, body, asked) in [
        (
          'Battle of Stanton',
          'The battle ended when the fleet withdrew.',
          'how did the battle of stanton end',
        ),
        (
          'Stanton System',
          'Stanton is a system of four corporate planets.',
          'tell me about the stanton system',
        ),
      ]) {
        final v = await const _SameVector().embed(asked);
        await db
            .into(db.loreChunks)
            .insert(
              LoreChunksCompanion.insert(
                kind: 'prose',
                title: title,
                body: body,
                sourceRef: 'galactapedia:$title',
                license: 'cig-text',
                embedding: v.buffer.asUint8List(),
              ),
            );
      }
      final r = DriftLoreRepository(db, embedder: const _SameVector());
      await r.warmUp();
      return r;
    }

    Future<LoreContext> ask(DriftLoreRepository r, String text) {
      final hit = r.resolveEntities(text).first;
      return r.retrieve(
        QuestionFrame(
          rawText: text,
          kind: QuestionKind.describe,
          entityHits: [hit],
        ),
      );
    }

    test('answers as the article, not the place', () async {
      final r = await withArticles();
      final ctx = await ask(r, 'how did the battle of stanton end');
      expect(ctx.candidates, isEmpty);
      expect(ctx.passages.first.title, 'Battle of Stanton');
    });

    test('a title that only adds a kind of place stays the place', () async {
      final r = await withArticles();
      final ctx = await ask(r, 'tell me about the stanton system');
      expect(ctx.candidates.single.ref.name, 'Stanton');
    });
  });
  group('a question about how an article ends', () {
    Future<DriftLoreRepository> withSiege() async {
      for (final (ref, body) in [
        ('galactapedia:siege', 'The siege began in spring. It was long and hard.'),
        ('galactapedia:siege#2', 'Many fell in the winter. Then the fleet withdrew. The siege ended with a treaty.'),
      ]) {
        final v = await const _SameVector().embed(body);
        await db.into(db.loreChunks).insert(LoreChunksCompanion.insert(
              kind: 'prose',
              title: 'Siege of Stanton',
              body: body,
              sourceRef: ref,
              license: 'cig-text',
              embedding: v.buffer.asUint8List(),
            ));
      }
      final r = DriftLoreRepository(db, embedder: const _SameVector());
      await r.warmUp();
      return r;
    }

    Future<LoreContext> ask(DriftLoreRepository r, String text, List<String> descriptors) {
      final hit = r.resolveEntities(text).first;
      return r.retrieve(QuestionFrame(
          rawText: text, kind: QuestionKind.describe, entityHits: [hit], descriptors: descriptors));
    }

    test('reads the closing sentences of the best piece and the one after it', () async {
      final r = await withSiege();
      final ctx = await ask(r, 'how did the siege of stanton end', const ['siege', 'stanton', 'end']);
      expect(ctx.passages.first.body, 'Then the fleet withdrew. The siege ended with a treaty.');
    });

    test('any other question about it still reads the piece as it is', () async {
      final r = await withSiege();
      final ctx = await ask(r, 'tell me about the siege of stanton', const ['siege', 'stanton']);
      expect(ctx.passages.first.body, 'The siege began in spring. It was long and hard.');
    });
  });
}

/// Every text is the same vector: every chunk is the best match for any question,
/// so a test decides by the rules after the search, not by what the fake knows.
class _SameVector implements TextEmbedder {
  const _SameVector();

  @override
  Future<Float32List> embed(String text) async =>
      Float32List(TextEmbedder.dimensions)..[0] = 1;

  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async => [
    for (final t in texts) await embed(t),
  ];

  @override
  Future<void> dispose() async {}
}
