import 'package:ava/game/data/db/database.dart' show EntityName;
import 'package:ava/game/data/lore/entity_index.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:flutter_test/flutter_test.dart';

EntityName _entity({
  required String id,
  required String name,
  required String nameNorm,
  required String kind,
  String? family,
}) =>
    EntityName(id: id, name: name, nameNorm: nameNorm, kind: kind, family: family);

void main() {
  final entities = [
    _entity(
      id: 'klwe_laserrepeater_s3',
      name: 'CF-337 Panther Repeater',
      nameNorm: 'cf 337 panther repeater',
      kind: 'item',
      family: 'KLWE:WeaponGun:LaserRepeater',
    ),
    _entity(
      id: 'klwe_laserrepeater_s1',
      name: 'CF-117 Badger Repeater',
      nameNorm: 'cf 117 badger repeater',
      kind: 'item',
      family: 'KLWE:WeaponGun:LaserRepeater',
    ),
    _entity(id: 'aegs_gladius', name: 'Gladius', nameNorm: 'gladius', kind: 'ship'),
    _entity(
        id: 'quantainium', name: 'Quantainium', nameNorm: 'quantainium', kind: 'commodity'),
    _entity(id: 'stanton-levski', name: 'Levski', nameNorm: 'levski', kind: 'location'),
    _entity(
      id: 'ShipAmmoSize3',
      name: 'Ship Ammunition - Size 3',
      nameNorm: 'ship ammunition size 3',
      kind: 'commodity',
    ),
  ];

  late EntityIndex index;
  setUp(() => index = EntityIndex.build(entities));

  test('exact match resolves at score 1.0', () {
    final hits = index.resolve('tell me about the gladius');
    expect(hits, isNotEmpty);
    expect(hits.first.ref.id, 'aegs_gladius');
    expect(hits.first.score, 1.0);
  });

  test('a multi-word exact name wins over any partial word match', () {
    final hits = index.resolve('what does the panther repeater do');
    expect(hits.first.ref.id, 'klwe_laserrepeater_s3');
    expect(hits.first.matchedText, 'panther repeater');
  });

  test('fuzzy match tolerates an STT misspelling', () {
    final hits = index.resolve('where do i get the panther repeeter');
    expect(hits, isNotEmpty);
    expect(hits.first.ref.id, 'klwe_laserrepeater_s3');
    expect(hits.first.score, 0.8);
  });

  test('phonetic match tolerates a homophone-shaped misspelling', () {
    final hits = index.resolve('tell me about the gladios');
    expect(hits, isNotEmpty);
    expect(hits.first.ref.id, 'aegs_gladius');
  });

  test('a family alias resolves to a family-only hit', () {
    final hits = index.resolve('where do i buy a laser repeater');
    expect(hits, isNotEmpty);
    final hit = hits.first;
    expect(hit.family, 'WeaponGun:LaserRepeater');
    expect(hit.ref.id, hit.family);
    expect(hit.score, 0.7);
  });

  test('a type alias spans every maker — "laser repeater" is not whichever '
      "maker's family happened to be indexed last (found live: Aopoa's lone "
      "Yeng'tu Repeater shadowed Klaus & Werner's eleven)", () {
    final index = EntityIndex.build([
      ...entities,
      _entity(
        id: 'AOPOA_LaserRepeater_S3',
        name: 'Yeng’tu Repeater',
        nameNorm: 'yeng tu repeater',
        kind: 'item',
        family: 'AOPOA:WeaponGun:LaserRepeater',
      ),
    ]);
    final hit = index.resolve('how heavy is a laser repeater').first;
    expect(hit.family, 'WeaponGun:LaserRepeater');
    expect(hit.ref.name, 'laser repeater');
  });

  test('stopwords alone never match', () {
    final hits = index.resolve('the and a');
    expect(hits, isEmpty);
  });

  test('resolves a commodity by name', () {
    final hits = index.resolve('where can i mine quantainium');
    expect(hits.first.ref.kind, EntityKind.commodity);
    expect(hits.first.ref.id, 'quantainium');
  });

  test('resolves a location by name', () {
    final hits = index.resolve('is levski a good place to trade');
    expect(hits.first.ref.kind, EntityKind.location);
    expect(hits.first.ref.id, 'stanton-levski');
  });

  test('a trailing bare-number pair ("size 3") is not indexed as a nickname '
      '— a "size 3 laser repeater" question must resolve the weapon family, '
      'not the unrelated "Ship Ammunition - Size 3" commodity it would '
      'otherwise exact-match on', () {
    final hits = index.resolve('how far does a size 3 laser repeater reach');
    expect(hits, isNotEmpty);
    expect(hits.first.ref.id, isNot('ShipAmmoSize3'));
    expect(hits.map((h) => h.ref.id), isNot(contains('ShipAmmoSize3')));
  });

  test('the commodity is still resolvable by its full name', () {
    final hits = index.resolve('where can i buy ship ammunition size 3');
    expect(hits.first.ref.id, 'ShipAmmoSize3');
  });

  test('respects the limit', () {
    final hits = index.resolve(
        'gladius panther repeater badger repeater quantainium levski', limit: 2);
    expect(hits.length, lessThanOrEqualTo(2));
  });
}
