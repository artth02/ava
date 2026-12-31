import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/lore/ingest/draft_json.dart';
import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/field_log.dart';
import 'package:ava/game/data/lore/ingest/star_citizen_wiki_source.dart';
import 'package:ava/game/data/lore/ingest/strata_mining_source.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _fixture(String name) =>
    jsonDecode(File('test/fixtures/lore/$name').readAsStringSync()) as Map<String, dynamic>;

/// What a parser made of a row, as text to compare.
typedef _Parse = Object? Function(Map<String, dynamic> row, FieldLog fields);

String _rows(void Function(CorpusDraft d) fill) {
  final d = CorpusDraft();
  fill(d);
  return jsonEncode([
    gamePartJson(d, const []),
    onlinePartJson(d, const []),
    [for (final i in d.images) '${i.url} ${i.thumbnailUrl} ${i.width} ${i.height} ${i.source}'],
    [for (final s in d.shops) '${s.place?.key} ${s.place?.name} ${s.place?.typeName} ${s.place?.parentName} ${s.place?.systemName}'],
  ]);
}

/// Every place in [node] that holds a value, as the keys that lead to it.
Iterable<List<Object>> _paths(Object? node, [List<Object> at = const []]) sync* {
  final entries = switch (node) {
    final Map<String, dynamic> m => m.entries.map((e) => (e.key as Object, e.value)),
    // One entry of a list stands for the rest.
    final List<dynamic> l when l.isNotEmpty => [(0 as Object, l.first)],
    _ => const <(Object, Object?)>[],
  };
  for (final (key, value) in entries) {
    yield [...at, key];
    yield* _paths(value, [...at, key]);
  }
}

/// A copy of [row] with [value] at [path].
Map<String, dynamic> _with(Map<String, dynamic> row, List<Object> path, Object? value) {
  final copy = jsonDecode(jsonEncode(row)) as Map<String, dynamic>;
  dynamic node = copy;
  for (final key in path.take(path.length - 1)) {
    node = node[key];
  }
  node[path.last] = value;
  return copy;
}

String _type(Object? v) => switch (v) {
      null => 'null',
      String() => 'text',
      num() => 'number',
      bool() => 'flag',
      List() => 'list',
      _ => 'object',
    };

const _wrong = <Object?>[5, 'x', true, ['x'], {'x': 1}, <Object>[], null];

void main() {
  test('a value is read, not there, or unreadable: only the last is named', () {
    final log = FieldLog();
    final f = log.row('item', 'A');
    expect(f.text('grade', 'B'), 'B');
    expect(f.text('grade', null), isNull);
    expect(f.text('grade', ''), isNull);
    expect(f.number('size', const <Object>[]), isNull, reason: 'the API writes an empty object as []');
    expect(log.unreadable, isEmpty);

    expect(f.text('grade', 5), isNull);
    final grade = log.unreadable['item.grade']!;
    expect((grade.read, grade.unreadable), (1, 1));
    expect(grade.examples, ['A = 5']);
  });

  test('a list keeps the entries it can read; a group read ten times is one value', () {
    final log = FieldLog();
    final f = log.row('item', 'A');
    expect(f.maps('ports', [{'name': 'a'}, 7]), [{'name': 'a'}]);
    expect(log.unreadable['item.ports']!.values, 2);

    final json = {'shield': 'none'};
    expect(f.at(json, 'shield.max_health'), isNull);
    expect(f.at(json, 'shield.regen_rate'), isNull);
    expect(log.unreadable['item.shield']!.unreadable, 1);
  });

  test('a few examples are kept, short, and the tally survives its JSON', () {
    final log = FieldLog();
    for (var i = 0; i < 9; i++) {
      log.row('item', 'I$i').text('grade', List.filled(50, i));
    }
    final back = FieldLog.parse(jsonDecode(jsonEncode(log.toJson())) as Map<String, dynamic>)['item.grade']!;
    expect(back.unreadable, 9);
    expect(back.examples, hasLength(kFieldExamples));
    expect(back.examples.first.length, lessThan(60));
    expect(() => FieldLog.parse({'item.grade': 3}), throwsFormatException);
  });

  test('the ship armor that stopped every 5.0.0 build: its grade is left out and named, the rest is kept', () {
    final log = FieldLog();
    final armor = parseItem({
      'uuid': 'u-1',
      'class_name': 'ARMR_ANVL_Liberator',
      'name': 'Hull Armor',
      'type': 'Armor',
      'grade': 5,
      'size': 1,
      'description': {'en_EN': 'Hull Armor'},
      'armor': {'signal_infrared': 1.2},
    }, kind: 'component', fields: log)!;
    expect(armor.item.grade, isNull);
    expect(armor.item.size, 1);
    expect(armor.attributes.map((a) => a.measure), contains(Measure.signalIr));
    expect(log.unreadable.keys, ['item.grade']);
    expect(log.unreadable['item.grade']!.examples, ['ARMR_ANVL_Liberator = 5']);
  });

  group('any field of the wrong type costs that value, and is named', () {
    void check(String what, Map<String, dynamic> row, _Parse parse, {required Set<String> ids}) {
      test(what, () {
        final normal = FieldLog();
        final before = parse(row, normal);
        expect(normal.unreadable, isEmpty, reason: 'the real row reads clean');
        var tried = 0;
        for (final path in _paths(row)) {
          if (ids.contains(path.join('.'))) continue;
          dynamic was = row;
          for (final key in path) {
            was = was[key];
          }
          for (final value in _wrong) {
            if (_type(value) == _type(was)) continue;
            // A description is a text per language, or one text; a size class a number or a text.
            if (value is String && const {'description', 'size_class'}.contains(path.last)) continue;
            tried++;
            final log = FieldLog();
            final Object? after;
            try {
              after = parse(_with(row, path, value), log);
            } catch (e) {
              fail('${path.join('.')} = $value stopped the build: $e');
            }
            final gone = value == null || (value is List && value.isEmpty);
            if (after != before && !gone && was != null) {
              expect(log.unreadable, isNotEmpty, reason: '${path.join('.')} = $value was lost without a word');
            }
          }
        }
        expect(tried, greaterThan(20));
      });
    }

    final terminal = {
      'price_buy': 10, 'price_sell': 5, 'price_rent': 2, 'terminal_id': 7, 'terminal_name': 'Shop',
      'starmap_location': {
        'name': 'Levski', 'slug': 'levski', 'type_name': 'Manmade', 'parent_name': 'Delamar', 'star_system_name': 'Nyx',
      },
    };
    final images = [
      {'original_url': 'https://a.b/c.png', 'thumbnail_url': 'https://a.b/t.png', 'original_width': 4, 'original_height': 3, 'source': 'a.b'},
    ];
    final maker = {'name': 'Klaus & Werner', 'code': 'KLWE', 'uuid': 'm-1'};
    final ports = [
      {
        'name': 'hardpoint_a', 'category_label': 'Turrets', 'sizes': {'min': 1, 'max': 3}, 'editable': true,
        'equipped_item': {'class_name': 'GUN_1', 'uuid': 'g-1', 'type': 'WeaponGun'},
        'compatible_types': [{'type': 'WeaponGun', 'sub_types': ['Gun']}],
        'ports': [{'name': 'inner', 'equipped_item_uuid': 'x-1'}],
      },
    ];

    String item(Map<String, dynamic> row, String kind, FieldLog fields) => _rows((d) {
          final p = parseItem(row, kind: kind, fields: fields);
          if (p == null) return;
          d.items.add(p.item);
          d.attributes.addAll(p.attributes);
          d.shops.addAll(p.shops);
          d.shopInventory.addAll(p.inventory);
          d.ports.addAll(p.ports);
          if (p.image case final image?) d.images.add(image);
        });

    check('a real gun, with everything a ship part can have', {
      ..._fixture('panther_repeater_item.json'),
      'manufacturer': maker,
      'images': images,
      'uex_prices': {'purchase': [terminal]},
      'ports': ports,
      'missile': {
        'damage_total': 7400, 'lock_time': 1.3, 'lock_range_max': 25000, 'speed': 686, 'flight': {'range': 30870},
        'signal_type': 'CrossSection',
      },
      'resource_network': {
        'usage': {'power': {'min': 1, 'max': 3}, 'coolant': {'min': 1, 'max': 2}},
        'generation': {'power': 4, 'coolant': 5},
        'states': [{'power_ranges': [{'start': 1, 'modifier': 0.7}]}],
      },
      'emission': {'ir': 1, 'em_min': 2, 'em_max': 3, 'em_per_segment': 4},
      'quantum_drive': {'standard_jump': {'drive_speed': 9, 'spool_up_time': 4.4}},
      'radar': {'aim_assist': {'distance_min_assignment': 1, 'distance_max_assignment': 2}},
      'shield': {'max_health': 3000, 'regen_rate': 600},
    }, (row, fields) => item(row, 'weaponGun', fields), ids: const {'class_name'});

    check('personal gear: a weapon, its attachment stats and armor values', {
      'class_name': 'gear_1', 'uuid': 'u-1', 'name': 'Gear', 'type': 'WeaponPersonal', 'sub_type': 'Small', 'size': 1,
      'grade': 'A', 'is_base_variant': false, 'rarity': 'Common', 'mass': 2, 'gforce_resistance': -0.125,
      'description': {'en_EN': 'A gun.'},
      'personal_weapon': {
        'type': 'Sniper Rifle', 'rpm': 60, 'range': 900, 'capacity': 8, 'damage_per_shot': 90,
        'modes': [{'damage_per_second': 100}],
        'spread': {'min': 0.1, 'max': 2, 'per_attack': 0.5, 'decay': 3},
        'ammunition': {'speed': 900, 'damage_drop_per_meter': {'total': 0.1}, 'damage_drop_min_distance': {'total': 200}},
      },
      'weapon_modifier': {
        'recoil': {'multiplier': 0.8}, 'spread': {'min_multiplier': 0.9, 'max_multiplier': 0.7}, 'damage_multiplier': 1.1,
        'fire_rate_multiplier': 1.2, 'projectile_speed_multiplier': 1.3, 'aim': {'zoom_scale': 4, 'second_zoom_scale': 8},
      },
      'suit_armor': {'damage_resistance_map': {'physical': 0.8, 'stun': 0.6}},
      'temperature_resistance': {'min': -30, 'max': 60},
      'radiation_resistance': {'maximum_radiation_capacity': 26, 'radiation_dissipation_rate': 1},
      'inventory': {'scu': 0.005},
    }, (row, fields) => item(row, 'armor', fields), ids: const {'class_name'});

    final gladius = _fixture('gladius_vehicle.json');
    check('a real ship', {
      ...gladius,
      'manufacturer': maker,
      'images': images,
      'uex_prices': {'purchase': [terminal], 'rental': [terminal]},
      'ports': ports,
      'turrets': {'manned': [{'hardpoint_name': 'hardpoint_a', 'is_pilot_slaveable': true}]},
    }, (row, fields) => _rows((d) {
          final p = parseVehicle(row, fields: fields);
          d.ships.add(p.ship);
          d.shipLoadouts.addAll(p.loadout);
          d.attributes.addAll(p.attributes);
          d.shops.addAll(p.shops);
          d.shopInventory.addAll(p.inventory);
          d.ports.addAll(p.ports);
          if (p.image case final image?) d.images.add(image);
        }), ids: const {'class_name'});

    check('a real commodity and where it is found', {
      ..._fixture('agricium_commodity.json'),
      'images': images,
      'uex_prices': {'purchase': [terminal]},
      'kind': 'mineable',
      'is_mineable': true,
      'locations': [
        {'name': 'Daymar', 'uuid': 'l-1', 'type': 'Moon', 'parent_name': 'Crusader', 'system': 'Stanton',
          'resources': [{'group_name': 'FPS_Mineables'}]},
      ],
    }, (row, fields) => '${_rows((d) {
          final p = parseCommodity(row, fields: fields);
          d.commodities.add(p.commodity);
          d.shops.addAll(p.shops);
          d.shopInventory.addAll(p.inventory);
          if (p.image case final image?) d.images.add(image);
        })}${[
          for (final f in parseFoundAt(row, 'c', fields: fields))
            '${f.method} ${f.place.key} ${f.place.name} ${f.place.typeName} ${f.place.parentName} ${f.place.systemName}',
        ]}', ids: const {'key'});

    check('a real blueprint', _fixture('killshot_blueprint.json'), (row, fields) => _rows((d) {
          final p = parseBlueprint(row, fields: fields);
          d.blueprints.add(p.blueprint);
          d.blueprintIngredients.addAll(p.ingredients);
        }), ids: const {'uuid'});

    check('what quality does to a part', {
      'uuid': 'b-1',
      'tiers': [
        {
          'requirements': {
            'kind': 'root',
            'children': [
              {
                'kind': 'group',
                'modifiers': [
                  {
                    'key': 'weapon_damage',
                    'value_segments': [
                      {'quality_min': 0, 'quality_max': 1000, 'modifier_at_start': 0.9, 'modifier_at_end': 1.1},
                    ],
                  },
                ],
              },
            ],
          },
        },
      ],
    }, (row, fields) => '${parseBlueprintQuality(row, fields: fields)?.value}', ids: const {'uuid'});

    check('a real mission', _fixture('challenging_contract_mission.json'), (row, fields) => _rows((d) {
          final p = parseMissionDrops(row, fields: fields);
          d.missions.add(p.mission);
          d.blueprintDrops.addAll(p.drops);
        }), ids: const {'uuid'});

    check('a real star system', _fixture('tamsa_starsystem.json'),
        (row, fields) => _rows((d) => d.locations.add(parseStarSystem(row, fields: fields))), ids: const {'code'});

    check('mining data', {
      'ore_elements': {'IRON': {'display_name': 'Iron', 'instability': 1, 'resistance': 2}},
      'scanner_signals': {'S1': {'ore_hint': 'IRON', 'signal_value': 3000, 'tier': 'common'}},
      'planets': {'HUR': {'name': 'Hurston', 'type': 'planet', 'system': 'Stanton'}},
      'locations': {'ABE': {'display_name': 'Aberdeen', 'type': 'moon', 'system': 'Stanton', 'parent': 'HUR'}},
      'location_ores': {'ABE': {'ores': {'ship': [{'ore': 'IRON', 'relative_probability': 40}]}}},
    }, (row, fields) => _rows((d) {
          const iron = {'iron': 'Iron'};
          d.attributes.addAll(strataCommodityAttributes(row, commodityIdByNormName: iron, fields: fields));
          final places = strataNewLocations(row,
              knownIdByNormName: const {}, systemIdByNormName: const {'stanton': 'STAN'}, fields: fields);
          d.locations.addAll(places);
          d.mineableSites.addAll(strataMineableSites(row,
              commodityIdByNormName: iron,
              locationIdByNormName: {for (final p in places) p.nameNorm: p.id},
              fields: fields));
          // The file's own five parts are its layout: without one the build stops.
        }), ids: const {
      'ore_elements', 'scanner_signals', 'planets', 'locations', 'location_ores',
      'ore_elements.IRON', 'scanner_signals.S1', 'planets.HUR', 'locations.ABE', 'location_ores.ABE',
    });
  });

  test('an id is never guessed: a row with none, or a wrong one, stops the build and is named', () {
    final panther = _fixture('panther_repeater_item.json');
    expect(() => parseItem({...panther, 'class_name': 12}, kind: 'weaponGun'),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', allOf(contains('Panther'), contains('12')))));
    expect(() => parseItem({...panther, 'class_name': null, 'uuid': null}, kind: 'weaponGun'), throwsFormatException);
    expect(() => parseVehicle({..._fixture('gladius_vehicle.json'), 'class_name': ['x']}), throwsFormatException);
    expect(() => parseBlueprint({'output_name': 'X'}), throwsFormatException);
    expect(() => parseMissionDrops({'title': 'X', 'uuid': 4}), throwsFormatException);
  });

  test('a value nobody can use costs its row, not the build: an ingredient with no amount, odds over 1', () {
    final log = FieldLog();
    final blueprint = parseBlueprint({
      'uuid': 'b-1',
      'ingredients': [
        {'name': 'Iron', 'quantity_scu': 0.5},
        {'name': 'Gold'},
        {'name': 'Tin', 'quantity': 1, 'quantity_scu': 0.5},
      ],
    }, fields: log);
    expect(blueprint.ingredients.map((i) => i.name), ['Iron']);
    expect(log.unreadable['blueprint.ingredient']!.unreadable, 2);

    final mission = parseMissionDrops({
      'uuid': 'm-1',
      'blueprints': [
        {'drop_chance': 40, 'pool_uuid': 'p-1', 'items': [{'blueprint_link': 'b-1'}]},
        {'drop_chance': 0.4, 'pool_uuid': 'p-2', 'items': [{'blueprint_link': 'b-1'}]},
      ],
    }, fields: log);
    expect(mission.drops.map((d) => d.poolId), ['p-2']);
    expect(log.unreadable['mission.pool.drop_chance']!.examples, ['m-1 = 40.0']);
  });
}
