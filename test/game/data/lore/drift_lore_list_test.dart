import 'package:ava/core/text/normalize.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/lore/drift_lore_repository.dart';
import 'package:ava/game/domain/lore/exploration.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/question_parser.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/universe_fixtures.dart';

/// Real-shaped rows for list questions: makers, ships by role, a weapon line
/// in sizes (the API calls sizes 2+ "variants"), places, ores by place,
/// terminals, blueprints with a giver, an ingredient and a starter.
Future<UniverseDatabase> _seed() async {
  final db = UniverseDatabase(NativeDatabase.memory());
  for (final (id, name) in [
    ('DRAK', 'Drake Interplanetary'),
    ('AEGS', 'Aegis Dynamics'),
    ('KLWE', 'Klaus & Werner'),
    ('HRST', 'Hurston Dynamics'),
  ]) {
    await db.into(db.manufacturers).insert(ManufacturersCompanion.insert(id: id, name: name));
  }
  for (final (id, name, maker, role, stats) in [
    ('DRAK_Buccaneer', 'Buccaneer', 'DRAK', 'Light Fighter', {Measure.dps: 1200, Measure.speedMax: 1400}),
    ('DRAK_Cutlass_Black', 'Cutlass Black', 'DRAK', 'Medium Freight / Gun Ship',
        {Measure.cargoScu: 46, Measure.speedMax: 1150}),
    // The same ship in its other flight mode: listed once.
    ('DRAK_Cutlass_Black_PU', 'Cutlass Black', 'DRAK', 'Medium Freight / Gun Ship',
        {Measure.cargoScu: 46, Measure.speedMax: 1150}),
    ('AEGS_Gladius', 'Gladius', 'AEGS', 'Light Fighter', {Measure.dps: 1944.5, Measure.speedMax: 1240}),
  ]) {
    await db.into(db.ships).insert(ShipsCompanion.insert(
        id: id,
        name: name,
        nameNorm: normalizeName(name),
        manufacturerId: Value(maker),
        role: role,
        description: '',
        hardpointSummary: ''));
    await putMeasures(db, EntityKind.ship, id, stats);
  }
  for (final (id, name, maker, size, dps, base) in [
    ('KLWE_LaserRepeater_S2', 'CF-227 Badger Repeater', 'KLWE', 2, 328.1, true),
    ('KLWE_LaserRepeater_S3', 'CF-337 Panther Repeater', 'KLWE', 3, 545.6, false),
    ('HRST_LaserRepeater_S3', 'Attrition-3 Repeater', 'HRST', 3, 501.7, false),
  ]) {
    await db.into(db.items).insert(ItemsCompanion.insert(
        id: id,
        name: name,
        nameNorm: normalizeName(name),
        family: '$maker:WeaponGun:LaserRepeater',
        kind: ItemKind.weaponGun.name,
        type: 'WeaponGun',
        subType: const Value('Gun'),
        size: Value(size),
        manufacturerId: Value(maker),
        description: 'A laser repeater.',
        baseVariant: Value(base)));
    await putMeasures(db, EntityKind.item, id, {Measure.dps: dps});
  }
  for (final (id, name, kind, parent) in [
    ('STANTON', 'Stanton', 'system', null),
    ('strata_hur', 'Hurston', 'planet', 'STANTON'),
    ('strata_mag', 'Magda', 'moon', 'strata_hur'),
    ('strata_abe', 'Aberdeen', 'moon', 'strata_hur'),
    ('starmap_lorville', 'Lorville', 'landingzone', 'strata_hur'),
    ('PYRO', 'Pyro', 'system', null),
    ('strata_py5', 'Pyro V', 'planet', 'PYRO'),
    ('strata_adir', 'Adir', 'moon', 'strata_py5'),
  ]) {
    await db.into(db.locations).insert(LocationsCompanion.insert(
        id: id, name: name, nameNorm: normalizeName(name), kind: kind, parentId: Value(parent)));
  }
  for (final (id, name, kind) in [
    ('Iron', 'Iron', 'mineral'),
    ('Aphorite', 'Aphorite', 'mineral'),
    ('Pitambu', 'Pitambu', 'harvestable'),
  ]) {
    await db.into(db.commodities).insert(
        CommoditiesCompanion.insert(id: id, name: name, nameNorm: normalizeName(name), kind: kind));
  }
  for (final (commodity, place, method, y) in [
    ('Iron', 'strata_adir', 'ship', 44.0),
    ('Iron', 'strata_mag', 'ship', 35.0),
    ('Aphorite', 'strata_adir', 'hand', 61.0),
    ('Pitambu', 'strata_hur', 'harvest', null),
  ]) {
    await db.into(db.mineableSites).insert(MineableSitesCompanion.insert(
        commodityId: commodity, locationId: place, method: method, yieldPercent: Value(y), note: ''));
  }
  await db.into(db.shops).insert(ShopsCompanion.insert(
      id: 'shop-lorville', name: 'Tammany and Sons - Lorville', locationId: const Value('starmap_lorville')));
  await db.into(db.shopInventory).insert(ShopInventoryCompanion.insert(
      shopId: 'shop-lorville', itemId: 'KLWE_LaserRepeater_S3', priceBuy: const Value(36308.0)));
  await db.into(db.shopInventory).insert(ShopInventoryCompanion.insert(
      shopId: 'shop-lorville', itemId: 'Iron', priceSell: const Value(350.0)));
  for (final (id, name, type, item, starter) in [
    ('bp-killshot', 'Killshot Rifle', 'FPS Weapon', null, false),
    ('bp-panther', 'CF-337 Panther Repeater', 'Weapon Gun', 'KLWE_LaserRepeater_S3', false),
    ('bp-helmet', 'Morozov-SH Helmet', 'Helmet (Armor)', null, true),
  ]) {
    await db.into(db.blueprints).insert(BlueprintsCompanion.insert(
        id: id,
        name: name,
        nameNorm: normalizeName(name),
        outputItemId: Value(item),
        outputType: type,
        defaultAvailable: starter));
  }
  await db.into(db.blueprintIngredients).insert(BlueprintIngredientsCompanion.insert(
      blueprintId: 'bp-panther', name: 'Hadanite', kind: 'item', quantity: const Value(7)));
  await db.into(db.commodities).insert(CommoditiesCompanion.insert(
      id: 'Hadanite', name: 'Hadanite', nameNorm: 'hadanite', kind: 'mineral'));
  await db.into(db.missions).insert(MissionsCompanion.insert(
      id: 'm1', title: 'A Challenging Contract', giver: const Value('Vaughn'), illegal: true));
  await db.into(db.blueprintDrops).insert(BlueprintDropsCompanion.insert(
      blueprintId: 'bp-killshot', missionId: 'm1', poolId: 'p1', dropChance: 1, poolSize: 3));
  return db;
}

void main() {
  late UniverseDatabase db;
  late DriftLoreRepository repo;

  setUp(() async {
    db = await _seed();
    repo = DriftLoreRepository(db);
    await repo.warmUp();
  });
  tearDown(() => db.close());

  Future<ListResult> list(String question) async {
    final frame = const QuestionParser().parse(question, entityHits: repo.resolveEntities(question));
    expect(frame.listing, isNotNull, reason: '"$question" should be a list question');
    return (await repo.retrieve(frame)).list!;
  }

  List<String> names(ListResult r) => [for (final e in r.entries) e.name];

  test('a maker\'s ships, each name once, fastest first ("ship" is never a role)', () async {
    final r = await list('What ships does Drake make?');
    expect(r.label, 'Drake Interplanetary ships');
    expect(names(r), ['Buccaneer', 'Cutlass Black']);
    expect(r.entries.first.keyText, '1,400 m/s');
  });

  test('fighters are listed by their DPS', () async {
    final r = await list('list the light fighters');
    expect(r.label, 'light fighters');
    expect(names(r), ['Gladius', 'Buccaneer']);
    expect(r.sortHeading, 'Hardest hitting');
  });

  test('a weapon line in one size: every maker\'s, the other sizes the API calls variants included',
      () async {
    final r = await list('what size 3 laser repeaters are there?');
    expect(names(r), ['CF-337 Panther Repeater', 'Attrition-3 Repeater']);
    expect(r.entries.first.keyText, '545.6 DPS');
  });

  test('places inside a place', () async {
    expect(names(await list('what moons does Hurston have?')), ['Aberdeen', 'Magda']);
  });

  test('what can be mined in a system, richest there first', () async {
    final r = await list('what can I mine in Pyro?');
    expect(names(r), ['Aphorite', 'Iron']);
    expect(r.entries.map((e) => e.keyText), ['~61%', '~44%']);
    expect(r.placeFacet, ListFacet.place);
  });

  test('buying and selling at a place', () async {
    expect(names(await list('what can I buy at Lorville?')), ['CF-337 Panther Repeater']);
    expect(names(await list('what can I sell at Lorville?')), ['Iron']);
  });

  test('blueprints by giver, by ingredient, and the ones a pilot starts with', () async {
    expect(names(await list('which blueprints drop from Vaughn missions?')), ['Killshot Rifle']);
    expect(names(await list('blueprints that need Hadanite')), ['CF-337 Panther Repeater']);
    expect(names(await list('which blueprints do I start with?')), ['Morozov-SH Helmet']);
  });

  test('a follow-up can narrow a list by what it has', () async {
    final r = await list('list some blueprints');
    expect(r.total, 3);
    expect(r.narrowers.keys, containsAll(['helmet', 'vaughn', 'start with']));
    expect(r.startCount, 1);
  });

  test('nothing named: the answer will ask what; an unknown word is reported', () async {
    expect((await list('list some')).namesNothing, isTrue);
    final zorblax = await list('list the zorblax ships');
    expect(zorblax.unmatched, ['zorblax']);
    expect(zorblax.total, 3);
  });

  test('an empty list says what the wider one has', () async {
    final r = await list('list Drake bombers');
    expect(r.total, 0);
    expect(r.broader, (label: 'Drake Interplanetary ships', total: 2));
  });
}
