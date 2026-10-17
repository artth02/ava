import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/proximity.dart';
import 'package:flutter_test/flutter_test.dart';

PlacePath _path(List<String> ids) => PlacePath([for (final id in ids) PlaceNode(id: id, name: id)]);

void main() {
  final lorville = _path(['lorville', 'hurston', 'stanton']);

  test('the place itself or one containing the pilot is "here"', () {
    expect(nearness(lorville, _path(['hurston', 'stanton'])), Nearness.here);
    expect(nearness(lorville, _path(['lorville', 'hurston', 'stanton'])), Nearness.here);
  });

  test('a parent shared below the system is "nearby"', () {
    expect(nearness(lorville, _path(['magda', 'hurston', 'stanton'])), Nearness.nearby);
    // The pilot's place is a parent of the site: Yela Belt from Yela.
    expect(nearness(_path(['yela', 'crusader', 'stanton']), _path(['yela_belt', 'yela', 'crusader', 'stanton'])),
        Nearness.nearby);
  });

  test('only the system shared is "sameSystem" — the system itself is never "here"', () {
    expect(nearness(lorville, _path(['lyria', 'arccorp', 'stanton'])), Nearness.sameSystem);
    expect(nearness(_path(['stanton']), _path(['magda', 'hurston', 'stanton'])), Nearness.sameSystem);
  });

  test('nothing shared, or no tree at all, is "elsewhere"', () {
    expect(nearness(lorville, _path(['adir', 'pyro_v', 'pyro'])), Nearness.elsewhere);
    expect(nearness(lorville, PlacePath.none), Nearness.elsewhere);
    expect(nearness(PlacePath.none, lorville), Nearness.elsewhere);
  });

  group('mostSpecificPlaceFirst: the place the others contain is the one meant', () {
    final tree = {
      'stanton': _path(['stanton']),
      'crusader': _path(['crusader', 'stanton']),
      'lorville': lorville,
      'new_babbage': _path(['new_babbage', 'microtech', 'stanton']),
    };
    PlacePath placeOf(String id) => tree[id] ?? PlacePath.none;
    EntityHit hit(String id, [EntityKind kind = EntityKind.location]) =>
        EntityHit(ref: EntityRef(kind: kind, id: id, name: id), score: 1, matchedText: id);
    List<String> ids(List<EntityHit> hits) => [for (final h in hits) h.ref.id];

    test('"I am on stanton close to crusader": Crusader, which Stanton contains', () {
      expect(ids(mostSpecificPlaceFirst([hit('stanton'), hit('crusader')], placeOf)),
          ['crusader', 'stanton']);
    });

    test('a subject keeps its place in the list; only the places are reordered', () {
      expect(
          ids(mostSpecificPlaceFirst(
              [hit('iron', EntityKind.commodity), hit('stanton'), hit('lorville')], placeOf)),
          ['iron', 'lorville', 'stanton']);
    });

    test('unrelated places, one place, or an unknown one: the first named stays first', () {
      expect(ids(mostSpecificPlaceFirst([hit('lorville'), hit('new_babbage')], placeOf)),
          ['lorville', 'new_babbage']);
      expect(ids(mostSpecificPlaceFirst([hit('crusader')], placeOf)), ['crusader']);
      expect(ids(mostSpecificPlaceFirst([hit('group:location:x'), hit('stanton')], placeOf)),
          ['group:location:x', 'stanton']);
    });
  });

  test('byNearness orders by tier and keeps the incoming order within one', () {
    final sites = [
      _path(['adir', 'pyro_v', 'pyro']),
      _path(['lyria', 'arccorp', 'stanton']),
      _path(['calliope', 'microtech', 'stanton']),
      _path(['magda', 'hurston', 'stanton']),
    ];
    expect([for (final p in byNearness(sites, lorville, (p) => p)) p.ids.first],
        ['magda', 'lyria', 'calliope', 'adir']);
  });
}
