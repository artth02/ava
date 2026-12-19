import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/place_split.dart';
import 'package:flutter_test/flutter_test.dart';

LocationDraft _place(String id, String name, String kind, [String? parent]) =>
    LocationDraft(id: id, name: name, nameNorm: name.toLowerCase(), kind: kind, parentId: parent);

void main() {
  final places = [
    _place('NYX', 'Nyx', 'system'),
    _place('PY', 'Pyro', 'system'),
    _place('strata_bloom', 'Bloom', 'planet', 'PY'),
    _place('gw_nyx', 'Stanton Gateway', 'station', 'NYX'),
    _place('gw_pyro', 'Stanton Gateway', 'station', 'PY'),
    _place('belt', 'Keeger Belt', 'asteroid_belt', 'NYX'),
    _place('cave', 'Deep Cave', 'hathor', 'belt'),
  ];
  const starmap = [
    {'uuid': 'u-pyro', 'slug': 'pyro', 'name': 'Pyro', 'type': {'name': 'Star'}},
    {'uuid': 'u-bloom', 'slug': 'bloom', 'name': 'Bloom', 'parent': {'name': 'Pyro'}},
    {'uuid': 'u-gw1', 'slug': 'stanton-gateway', 'name': 'Stanton Gateway', 'parent': {'name': 'Nyx'}},
    {'uuid': 'u-gw2', 'slug': 'stanton-gateway-2', 'name': 'Stanton Gateway', 'parent': {'name': 'Pyro'}},
  ];

  test('a place gets the game\'s uuid by name, a shared name by what it is under', () {
    final uuids = {
      for (final g in placeGameIds(places, starmap))
        if (g.idType == GameIdType.uuid) g.entityId: g.value,
    };
    expect(uuids, {'PY': 'u-pyro', 'strata_bloom': 'u-bloom', 'gw_nyx': 'u-gw1', 'gw_pyro': 'u-gw2'});
  });

  test('several rows and nothing to tell them apart: no id, never a guess', () {
    final ids = placeGameIds([_place('x', 'Comm Array', 'station')], const [
      {'uuid': 'a', 'name': 'Comm Array'},
      {'uuid': 'b', 'name': 'Comm Array'},
    ]);
    expect(ids, isEmpty);
  });

  test('the game half keeps systems, what the star map has and what those sit under', () {
    expect(gamePlaces(places, known: {'strata_bloom'}, referenced: const {}), {'NYX', 'PY', 'strata_bloom'});
    expect(gamePlaces(places, known: const {}, referenced: {'cave'}), {'NYX', 'PY', 'belt', 'cave'},
        reason: 'a referenced place brings its parents');
  });
}
