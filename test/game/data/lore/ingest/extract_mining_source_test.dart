import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/data/lore/ingest/extract_mining_source.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _rock(String key, String ore, num signature) => {
      'Key': key,
      'Signature': signature,
      'Composition': {
        'Parts': [
          {'Key': 'InertMaterials', 'ResourceTypeUUID': 'inert', 'MaxPercentage': 90},
          {'Key': ore, 'ResourceTypeUUID': ore, 'MaxPercentage': 40},
          {'Key': 'Other', 'ResourceTypeUUID': 'other', 'MaxPercentage': 10},
        ],
      },
    };

void main() {
  Map<(String, Measure), MeasureValue> read(List<Map<String, dynamic>> rocks,
      {List<String>? skipped, List<String>? conflicts}) {
    final rows = extractMiningAttributes(
      commodities: const [
        {'UUID': 'ore-iron', 'Key': 'Ore_Iron', 'Instability': 10, 'Resistance': 0.2, 'RefinedVersionUUID': 'iron'},
        {'UUID': 'iron', 'Key': 'Iron', 'Instability': 999, 'Resistance': 0.9},
        {'UUID': 'hadanite', 'Key': 'Hadanite', 'Instability': 50, 'Resistance': 0.1},
        {'UUID': 'new', 'Key': 'Ore_New', 'Instability': 1, 'Resistance': 0.1},
        {'UUID': 'cloth', 'Key': 'Cloth'},
      ],
      resources: rocks,
      commodityIdByUuid: const {'iron': 'iron', 'hadanite': 'hadanite', 'cloth': 'cloth'},
      onSkip: skipped?.add,
      onConflict: conflicts?.add,
    );
    return {for (final r in rows) (r.entityId, r.measure): r.value};
  }

  test('an ore\'s stats sit on what it refines into, and win over the metal\'s made-up ones', () {
    final skipped = <String>[];
    final m = read([
      _rock('MineableRock_AsteroidRare_Iron', 'ore-iron', 3600),
      _rock('MineableRock_SurfaceRare_Iron', 'ore-iron', 3600),
      _rock('MineableRock_FPS_Hadanite', 'hadanite', 600),
      _rock('AsteroidCTypeMineableRock_Iron', 'ore-iron', 4700),
      _rock('MineableRock_test_Iron', 'ore-iron', 1),
    ], skipped: skipped);
    expect(m[('iron', Measure.miningInstability)], MeasureValue.number(10));
    expect(m[('iron', Measure.scannerSignal)], MeasureValue.number(3600), reason: 'type and test rocks left out');
    expect(m[('iron', Measure.rarity)], MeasureValue.text('Rare'));
    expect(m[('hadanite', Measure.scannerSignal)], MeasureValue.number(600));
    expect(m.containsKey(('hadanite', Measure.rarity)), isFalse);
    expect(m.keys.any((k) => k.$1 == 'cloth'), isFalse);
    expect(skipped, ['Ore_New']);
  });

  test('two rarities for one ore: none, and it says so', () {
    final conflicts = <String>[];
    final m = read([
      _rock('MineableRock_AsteroidRare_Iron', 'ore-iron', 3600),
      _rock('MineableRock_AsteroidCommon_Iron', 'ore-iron', 4200),
    ], conflicts: conflicts);
    expect(m.containsKey(('iron', Measure.rarity)), isFalse);
    expect(conflicts, contains(contains('Common/Rare')));
  });

  test('an ore whose rocks show two scanner numbers keeps the one most show, never an average', () {
    final conflicts = <String>[];
    final m = read([
      _rock('MineableRock_SurfaceRare_Iron_v5', 'ore-iron', 1800),
      _rock('MineableRock_AsteroidRare_Iron', 'ore-iron', 3600),
      _rock('MineableRock_SurfaceRare_Iron', 'ore-iron', 3600),
      _rock('MineableRock_GroundVehicle_Hadanite', 'hadanite', 4000),
      _rock('MineableRock_FPS_Hadanite', 'hadanite', 3000),
    ], conflicts: conflicts);
    expect(m[('iron', Measure.scannerSignal)], MeasureValue.number(3600));
    expect(m[('hadanite', Measure.scannerSignal)], MeasureValue.number(3000), reason: 'the lowest of a tie');
    expect(conflicts, ['iron scanner signal: 1800/3600, kept 3600', 'hadanite scanner signal: 3000/4000, kept 3000']);
  });

  test('a value Strata has otherwise, or that the game files lack, is a line for the report', () {
    AttributeDraft row(String id, num v) =>
        AttributeDraft.number(EntityKind.commodity, id, Measure.miningInstability, v)!;
    expect(miningDifferences([row('iron', 10)], [row('iron', 10)]), isEmpty);
    expect(miningDifferences([row('iron', 10)], [row('iron', 12), row('gold', 5)]), [
      contains('iron miningInstability: game files'),
      contains('gold miningInstability: not in the game files'),
    ]);
  });

  test('the newest commit of a version is the one built from', () {
    Map<String, dynamic> commit(String sha, String message) => {'sha': sha, 'commit': {'message': message}};
    final commits = [
      commit('c', '4.10.4-PTU.9'),
      commit('b', '4.10.3-LIVE.1\n\nfixed'),
      commit('a', '4.10.3-LIVE.1'),
    ];
    expect(extractRevision(commits, '4.10.3-LIVE.1'), 'b');
    expect(() => extractRevision(commits, '4.9-LIVE.1'), throwsStateError);
  });
}
