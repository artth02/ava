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
  group('strataCommoditySpecs', () {
    test('averages scanner_signal across multiple entries for one ore', () {
      final specs = strataCommoditySpecs(_fixture);
      expect(specs['iron'], {
        'mining_instability': 50.0,
        'mining_resistance': -0.4,
        'scanner_signal': 4300.0, // (4270 + 4330) / 2
      });
    });

    test('an ore with no scanner_signals entry omits scanner_signal', () {
      final specs = strataCommoditySpecs(_fixture);
      expect(specs['tungsten'], {'mining_instability': 0.0, 'mining_resistance': -0.4});
    });

    test('an ore with no numeric specs at all is omitted entirely', () {
      final specs = strataCommoditySpecs(_fixture);
      expect(specs.containsKey('aslarite'), isFalse);
    });
  });

  group('strataNewLocations', () {
    test('creates a new location for a name with no existing match, '
        'resolving its parent system', () {
      final locs = strataNewLocations(
        _fixture,
        knownNormNames: {'levski'}, // Levski already ingested from the wiki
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
        knownNormNames: {'levski', 'aaron halo'},
        systemIdByNormName: {'stanton': 'STANTON'},
      );
      expect(locs, isEmpty);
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
