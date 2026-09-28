import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/strata_mining_source.dart';
import 'package:flutter_test/flutter_test.dart';

/// A small, real slice of `mining_data.json`
/// (https://github.com/SeekND/Strata) — same shape as the live file, trimmed
/// to the ores/locations these tests exercise.
final _fixture = {
  'ore_elements': {
    'IRON': {'display_name': 'Iron', 'instability': 50.0, 'resistance': -0.4},
    'TUNGSTEN': {'display_name': 'Tungsten', 'instability': 0.0, 'resistance': -0.4},
    'ASLARITE': {'display_name': 'Aslarite'}, // no scanner_signals entry
  },
  'scanner_signals': {
    'asteroidcommon_iron': {
      'signal_value': 4270.0, 'mining_context': 'asteroid', 'tier': 'common', 'ore_hint': 'IRON',
    },
    'asteroidrare_iron': {
      'signal_value': 4330.0, 'mining_context': 'asteroid', 'tier': 'rare', 'ore_hint': 'IRON',
    },
  },
  'locations': {
    'AARON_HALO': {'display_name': 'Aaron Halo', 'system': 'Stanton', 'type': 'asteroid_belt'},
    'STANTON_LEVSKI': {'display_name': 'Levski', 'system': 'Stanton', 'type': 'city'},
  },
  'location_ores': {
    'AARON_HALO': {
      'ores': {
        'ship': [
          {'ore': 'IRON', 'relative_probability': 20.75},
          {'ore': 'GHOSTONIUM', 'relative_probability': 5.0}, // unmatched ore
        ],
      },
    },
    'UNKNOWN_SITE': {
      'ores': {
        'ship': [
          {'ore': 'TUNGSTEN', 'relative_probability': 10.0},
        ],
      },
    },
  },
};

void main() {
  group('strataCommodityAttributes', () {
    Map<Measure, MeasureValue> statsOf(String id) {
      final attrs = strataCommodityAttributes(_fixture,
          commodityIdByNormName: {'iron': 'Iron', 'tungsten': 'Tungsten', 'aslarite': 'Aslarite'});
      return {
        for (final a in attrs)
          if (a.entityId == id) a.measure: a.value,
      };
    }

    test('averages the scanner signal across multiple entries for one ore', () {
      expect(statsOf('Iron'), {
        Measure.miningInstability: MeasureValue.number(50),
        Measure.miningResistance: MeasureValue.number(-0.4),
        Measure.scannerSignal: MeasureValue.number(4300), // (4270 + 4330) / 2
      });
    });

    test('an ore with no scanner_signals entry has no scanner signal', () {
      expect(statsOf('Tungsten').keys,
          {Measure.miningInstability, Measure.miningResistance});
    });

    test('an ore with no numeric stats writes nothing', () {
      expect(statsOf('Aslarite'), isEmpty);
    });

    test('one ore listed per mining method (CARINITE / CARINITE_vehicle, found '
        'live) writes one row per measure; a disagreeing duplicate is reported', () {
      final conflicts = <String>[];
      final attrs = strataCommodityAttributes({
        'ore_elements': {
          'CARINITE': {'display_name': 'Carinite', 'instability': 300.0, 'resistance': 0.5},
          'CARINITE_vehicle': {'display_name': 'Carinite', 'instability': 300.0, 'resistance': 0.7},
        },
      }, commodityIdByNormName: {'carinite': 'Carinite'}, onConflict: conflicts.add);

      expect(attrs, hasLength(2));
      expect({for (final a in attrs) a.measure: a.value}[Measure.miningResistance],
          MeasureValue.number(0.5));
      expect(conflicts, hasLength(1));
      expect(conflicts.single, contains('miningResistance'));
    });

    test('an ore matching no ingested commodity is skipped, never guessed', () {
      final attrs = strataCommodityAttributes(_fixture, commodityIdByNormName: {'iron': 'Iron'});
      expect(attrs.map((a) => a.entityId).toSet(), {'Iron'});
      expect(attrs.every((a) => a.entityKind == EntityKind.commodity), isTrue);
    });

    test('rarity comes from the scanner-signal tier; the fps/vehicle tiers name '
        'a mining method, not a rarity', () {
      final attrs = strataCommodityAttributes({
        'ore_elements': {
          'QUANTANIUM': {'display_name': 'Quantanium', 'instability': 950.0},
          'HADANITE': {'display_name': 'Hadanite'},
        },
        'scanner_signals': {
          'asteroidlegendary_quantainium': {'tier': 'legendary', 'ore_hint': 'QUANTANIUM'},
          'surfacelegendary_quantainium': {'tier': 'legendary', 'ore_hint': 'QUANTANIUM'},
          'fps_hadanite': {'tier': 'fps', 'ore_hint': 'HADANITE'},
        },
      }, commodityIdByNormName: {'quantanium': 'Quantanium', 'hadanite': 'Hadanite'});

      final rarity = {
        for (final a in attrs)
          if (a.measure == Measure.rarity) a.entityId: a.value,
      };
      expect(rarity, {'Quantanium': MeasureValue.text('Legendary')});
    });

    test('disagreeing tiers: no rarity, reported', () {
      final conflicts = <String>[];
      final attrs =
          strataCommodityAttributes(_fixture, commodityIdByNormName: {'iron': 'Iron'}, onConflict: conflicts.add);
      expect(attrs.where((a) => a.measure == Measure.rarity), isEmpty);
      expect(conflicts.single, allOf(contains('rarity'), contains('common/rare')));
    });
  });

  group('commodityJoinKeys', () {
    const commodities = [
      CommodityDraft(id: 'Quantanium', name: 'Quantainium', nameNorm: 'quantainium', kind: 'mineral'),
      CommodityDraft(
          id: 'CarinitePure', name: 'Carinite (Pure)', nameNorm: 'carinite pure', kind: 'mineral'),
      CommodityDraft(id: 'Iron', name: 'Iron', nameNorm: 'iron', kind: 'mineral'),
    ];

    test("joins Strata's own spelling through the wiki id — Quantainium had no "
        'mine site and no mining stat', () {
      final keys = commodityJoinKeys(commodities);
      expect(keys['quantanium'], 'Quantanium', reason: 'Strata: "Quantanium"');
      expect(keys['carinitepure'], 'CarinitePure', reason: 'Strata: "Carinitepure"');
      expect(keys['quantainium'], 'Quantanium', reason: 'the name still joins');
      expect(keys['iron'], 'Iron');
    });

    test("an id never takes a key another commodity's name already holds", () {
      final keys = commodityJoinKeys(const [
        CommodityDraft(id: 'Tin', name: 'Tin', nameNorm: 'tin', kind: 'mineral'),
        CommodityDraft(id: 'TIN', name: 'Tin (Ore)', nameNorm: 'tin ore', kind: 'mineral'),
      ]);
      expect(keys['tin'], 'Tin');
      expect(keys['tin ore'], 'TIN');
    });
  });

  group('strataNewLocations', () {
    test('creates a new location for a name with no existing match, '
        'resolving its parent system', () {
      final locs = strataNewLocations(
        _fixture,
        knownIdByNormName: {'levski': 'starmap_levski'}, // Levski already ingested from the wiki
        systemIdByNormName: {'stanton': 'STANTON'},
      );

      expect(locs, hasLength(1));
      expect(locs.single.id, 'strata_aaron_halo');
      expect(locs.single.name, 'Aaron Halo');
      expect(locs.single.kind, 'asteroid_belt');
      expect(locs.single.parentId, 'STANTON');
    });

    test('skips a location that already has a match', () {
      final locs = strataNewLocations(
        _fixture,
        knownIdByNormName: {'levski': 'starmap_levski', 'aaron halo': 'x'},
        systemIdByNormName: {'stanton': 'STANTON'},
      );
      expect(locs, isEmpty);
    });

    // Live shape: moons point at a planet code, some planets are only in
    // `planets` (Pyro V is no mining site), and a body can be listed both as
    // a planet and as a site.
    const tree = {
      'planets': {
        'HUR': {'name': 'Hurston', 'system': 'Stanton', 'orbit_ring': 1},
        'CRU': {'name': 'Crusader', 'system': 'Stanton', 'orbit_ring': 2},
        'PY5': {'name': 'Pyro V', 'system': 'Pyro', 'orbit_ring': 6},
      },
      'locations': {
        'HUR': {'display_name': 'Hurston', 'system': 'Stanton', 'parent': null, 'type': 'planet'},
        'MAG': {'display_name': 'Magda', 'system': 'Stanton', 'parent': 'HUR', 'type': 'moon'},
        'YEL': {'display_name': 'Yela', 'system': 'Stanton', 'parent': 'CRU', 'type': 'moon'},
        'YELB': {'display_name': 'Yela Belt', 'system': 'Stanton', 'parent': 'YEL', 'type': 'ring'},
        'ADI': {'display_name': 'Adir', 'system': 'Pyro', 'parent': 'PY5', 'type': 'moon'},
        'HUR-L1': {'display_name': 'HUR-L1', 'system': 'Stanton', 'parent': 'HUR', 'type': 'lagrange'},
        'GHOST': {'display_name': 'Ghost Moon', 'system': 'Stanton', 'parent': 'NOPE', 'type': 'moon'},
      },
    };

    test('moons hang under their planet, rings under their moon, planets under the system', () {
      final unresolved = <String>[];
      final locs = strataNewLocations(
        tree,
        knownIdByNormName: const {},
        systemIdByNormName: {'stanton': 'STANTON', 'pyro': 'PYRO'},
        onUnresolvedParent: unresolved.add,
      );
      final parent = {for (final l in locs) l.name: l.parentId};

      expect(parent['Hurston'], 'STANTON');
      expect(parent['Crusader'], 'STANTON', reason: 'a planet only listed under "planets"');
      expect(parent['Magda'], 'strata_hur');
      expect(parent['Yela'], 'strata_cru');
      expect(parent['Yela Belt'], 'strata_yel');
      expect(parent['Adir'], 'strata_py5');
      expect(parent['HUR-L1'], 'strata_hur');
      expect(locs.where((l) => l.name == 'Hurston'), hasLength(1), reason: 'one row per body');
      expect(parent['Ghost Moon'], 'STANTON', reason: 'an unknown parent code falls back to the system');
      expect(unresolved, ['GHOST -> NOPE']);
    });

    test('a parent already ingested under the same name is reused, not duplicated', () {
      final locs = strataNewLocations(
        tree,
        knownIdByNormName: const {'hurston': 'wiki_hurston'},
        systemIdByNormName: {'stanton': 'STANTON', 'pyro': 'PYRO'},
      );
      expect(locs.where((l) => l.name == 'Hurston'), isEmpty);
      expect(locs.firstWhere((l) => l.name == 'Magda').parentId, 'wiki_hurston');
    });
  });

  group('strataMineableSites', () {
    test('resolves ore and location by normalized name, builds a readable note', () {
      final skipped = <String>[];
      final sites = strataMineableSites(
        _fixture,
        commodityIdByNormName: {'iron': 'iron', 'tungsten': 'tungsten'},
        locationIdByNormName: {'aaron halo': 'strata_aaron_halo'},
        onSkip: skipped.add,
      );

      expect(sites, hasLength(1));
      expect(sites.single.commodityId, 'iron');
      expect(sites.single.locationId, 'strata_aaron_halo');
      expect(sites.single.note, 'Ship mining, ~20.8% relative yield.');
      expect(sites.single.method, SiteMethod.ship);
      expect(sites.single.yieldPercent, 20.75); // the note rounds it
    });

    test('skips an unresolvable ore and an unresolvable location, both counted', () {
      final skipped = <String>[];
      strataMineableSites(
        _fixture,
        commodityIdByNormName: {'iron': 'iron', 'tungsten': 'tungsten'},
        locationIdByNormName: {'aaron halo': 'strata_aaron_halo'},
        onSkip: skipped.add,
      );

      expect(skipped, contains('commodity:GHOSTONIUM'));
      expect(skipped, contains('location:UNKNOWN_SITE'));
    });
  });
}
