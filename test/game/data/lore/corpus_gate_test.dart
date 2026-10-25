import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_gate.dart';
import 'package:flutter_test/flutter_test.dart';

CorpusBuildManifest _build(Map<String, int> counts, {String version = '4.10.1-LIVE.1'}) => CorpusBuildManifest(
      corpusVersion: 10,
      schemaVersion: 9,
      gameVersion: version,
      sourceBuiltAt: DateTime.utc(2026, 10, 25),
      dbBuiltAt: DateTime.utc(2026, 10, 25, 1),
      embeddingModel: 'm',
      counts: counts,
      bytes: 100,
      sha256: 'b' * 64,
      chunksEmbedded: 10,
      chunksReused: 90,
    );

void main() {
  group('shrink limits', () {
    test('a few rows gone is a patch; a lot gone is a broken source', () {
      expect(shrinkFindings({'ships': 299}, {'ships': 296}), isEmpty);
      final broken = shrinkFindings({'ships': 299}, {'ships': 41});
      expect(broken.single.stops, isTrue);
      expect(broken.single.message, contains('ships dropped 86%'));
    });

    test('each kind of data has its own limit', () {
      expect(shrinkFindings({'items': 100}, {'items': 94}).single.stops, isTrue, reason: '6% > 5%');
      expect(shrinkFindings({'blueprints': 100}, {'blueprints': 94}), isEmpty, reason: '6% <= 10%');
      expect(shrinkFindings({'shop_inventory': 100}, {'shop_inventory': 86}), isEmpty, reason: '14% <= 15%');
      expect(shrinkFindings({'ports': 100}, {'ports': 10}), isEmpty, reason: 'no limit, only the zero rule');
    });

    test('growth never stops a build; an empty table always does', () {
      expect(shrinkFindings({'ships': 299}, {'ships': 400}), isEmpty);
      expect(shrinkFindings({'ports': 100}, {'ports': 0}).single.stops, isTrue);
      expect(shrinkFindings({}, {'ships': 0}).single.stops, isTrue, reason: 'even on a first build');
    });

    test('an accepted shrink is reported, not stopped on; never down to zero', () {
      final ok = shrinkFindings({'items': 100}, {'items': 50}, accepted: {'items'});
      expect(ok.single.stops, isFalse);
      expect(ok.single.message, contains('accepted'));
      expect(shrinkFindings({'items': 100}, {'items': 0}, accepted: {'items'}).single.stops, isTrue);
    });
  });

  group('simulator', () {
    const before = {'power generated': (ships: 290, within1: 290, within5: 290)};

    test('a ship or two either way is noise', () {
      expect(simFindings(before, {'power generated': (ships: 289, within1: 287, within5: 289)}), isEmpty);
    });

    test('a stat that stops matching, or vanishes, stops the build', () {
      expect(simFindings(before, {'power generated': (ships: 290, within1: 200, within5: 250)}).single.stops,
          isTrue);
      expect(simFindings(before, {}).single.stops, isTrue);
    });

    test('reads what sim_check.dart --json writes', () {
      expect(simStatsFromJson({'IR, shields': {'ships': 290, 'within1': 284, 'within5': 288}}),
          {'IR, shields': (ships: 290, within1: 284, within5: 288)});
      expect(() => simStatsFromJson({'x': 3}), throwsFormatException);
    });
  });

  test('the report says pass or stop, why, and what changed', () {
    final stopped = renderReport(
      build: _build({'ships': 41}, version: '4.10.2-LIVE.2'),
      lastGood: _build({'ships': 299}),
      sim: const {'pilot DPS': (ships: 256, within1: 228, within5: 240)},
      lastGoodSim: const {'pilot DPS': (ships: 256, within1: 228, within5: 240)},
      questionsPassed: false,
      findings: shrinkFindings({'ships': 299}, {'ships': 41}),
    );
    expect(stopped, startsWith('# Corpus build: STOPPED'));
    expect(stopped, contains('(was 4.10.1-LIVE.1)'));
    expect(stopped, contains('**shrink**: ships dropped 86%'));
    expect(stopped, contains('**failed**'));
    expect(stopped, contains('| ships | 299 | 41 | -258 |'));
    expect(stopped, contains('| pilot DPS | 228/256 | 228/256 |'));

    final first = renderReport(
      build: _build({'ships': 299}),
      lastGood: null,
      sim: const {},
      lastGoodSim: null,
      questionsPassed: true,
      findings: const [],
    );
    expect(first, startsWith('# Corpus build: PASSED'));
    expect(first, contains('(first checked build)'));
    expect(first, contains('| ships | - | 299 | new |'));
  });
}
