import 'package:ava/game/data/db/universe_part.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_gate.dart';
import 'package:ava/game/data/lore/ingest/field_log.dart';
import 'package:flutter_test/flutter_test.dart';

CorpusBuildManifest _build(Map<String, int> counts, {String version = '4.10.1-LIVE.1'}) => CorpusBuildManifest(
      part: UniversePart.game,
      channel: 'live',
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

  group('questions', () {
    String run(List<String> broken, {bool finished = true}) => [
          '00:01 +0: real corpus',
          for (final q in broken) '[BROKEN] $q',
          if (finished) '[ASKED] 98 questions',
          '00:02 +0 -1: Some tests failed.',
        ].join('\r\n');
    List<(String, bool)> judged(String now, {String? before}) =>
        [for (final f in questionFindings(now, before: before)) (f.message, f.stops)];

    test('what already failed with the last good prices is named, not stopped on', () {
      expect(judged(run(['How big is the Gladius?']), before: run(['How big is the Gladius?', 'Where is iron?'])),
          [('failed with the last good online half too: How big is the Gladius?', false)]);
    });

    test('a question the new prices broke stops the build', () {
      expect(judged(run(['How big is the Gladius?', 'Where can I buy it?']), before: run(['How big is the Gladius?'])), [
        ('newly failing: Where can I buy it?', true),
        ('failed with the last good online half too: How big is the Gladius?', false),
      ]);
    });

    test('numbers a patch changed are read out for the report', () {
      expect(movedNumbers('[MOVED] Gladius DPS?: was "1"\r\n[ASKED] 2 questions'), ['Gladius DPS?: was "1"']);
    });

    test('nothing to compare with, or a run that never finished, stops the build', () {
      const all = [('the question corpus fails against these halves', true)];
      expect(judged(run(['a'])), all);
      expect(judged(run(['a']), before: run(['a'], finished: false)), all);
      expect(judged(run(['a'], finished: false), before: run(['a'])), all);
      expect(judged(run([]), before: run([])), all, reason: 'failed, but not over a question');
    });
  });

  group('fields', () {
    test('the odd unreadable value is named, not stopped on; over 1% of a field is a source that changed', () {
      final one = FieldCount(read: 9430, unreadable: 1, examples: ['ARMR_ANVL_Liberator = 5']);
      expect(unreadableFindings({'item.grade': one}), isEmpty);
      expect(unreadableNote('item.grade', one),
          'item.grade: 1 of 9431 values unreadable (ARMR_ANVL_Liberator = 5)');
      expect(unreadableFindings({'item.aimAssistMax': FieldCount(read: 65, unreadable: 1)}), isEmpty,
          reason: 'one radar of 66 is 1.5%, and still one radar');
      expect(unreadableFindings({'item.grade': FieldCount(read: 9400, unreadable: 90)}), isEmpty, reason: 'under 1%');

      final broken = unreadableFindings({'item.grade': FieldCount(read: 9000, unreadable: 431)});
      expect(broken.single.stops, isTrue);
      expect(broken.single.message, contains('item.grade: 431 of 9431'));
      expect(unreadableFindings({'item.grade': FieldCount(unreadable: 5)}).single.stops, isTrue);
    });

    test('a field most of a kind had and few have now stops the build, however many rows there are', () {
      const before = {'shield.size': (filled: 67, rows: 67), 'ship.career': (filled: 200, rows: 300)};
      expect(fillFindings(before, {'shield.size': (filled: 60, rows: 60), 'ship.career': (filled: 210, rows: 330)}), isEmpty,
          reason: 'a patch adds and removes things');
      expect(
          fillFindings({'component.dps': (filled: 178, rows: 546)}, {'component.dps': (filled: 182, rows: 669)}), isEmpty,
          reason: 'new rows of a sort that never has it took nothing away');
      final gone = fillFindings(before, {'shield.size': (filled: 0, rows: 70), 'ship.career': (filled: 200, rows: 300)});
      expect(gone.single.stops, isTrue);
      expect(gone.single.message, contains('shield.size: 0 of 70 have it, was 67 of 67'));
      expect(fillFindings(before, {'ship.career': (filled: 200, rows: 300)}).single.message, contains('shield.size'),
          reason: 'a kind that vanished took its fields along');
      expect(fillFindings({'bomb.size': (filled: 19, rows: 19)}, {}), isEmpty, reason: 'too few to tell');
    });

    test('an accepted field is reported, not stopped on', () {
      final read = unreadableFindings({'item.grade': FieldCount(unreadable: 50)}, accepted: {'item.grade'});
      final fill = fillFindings({'shield.size': (filled: 67, rows: 67)}, {}, accepted: {'shield.size'});
      expect([for (final f in [...read, ...fill]) f.stops], [false, false]);
      expect(read.single.message, contains('accepted'));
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

  group('ids', () {
    const was = {'item A': (uuid: 'u1', nameNorm: 'panther')};

    test('another uuid and another name is another thing: the pilot\'s hangar would show it', () {
      final f = idFindings(was, {'item A': (uuid: 'u2', nameNorm: 'bulldog')});
      expect(f.single.stops, isTrue);
      expect(f.single.message, 'item A was "panther", is "bulldog"');
      expect(idFindings(was, {'item A': (uuid: 'u2', nameNorm: 'bulldog')}, accepted: true).single.stops, isFalse);
    });

    test('a rename, a new key for the same thing and a removed one are not', () {
      expect(idFindings(was, {'item A': (uuid: 'u1', nameNorm: 'panther repeater')}), isEmpty);
      expect(idFindings(was, {'item A': (uuid: 'u2', nameNorm: 'panther')}), isEmpty);
      expect(idFindings(was, const {}), isEmpty);
    });
  });

  group('prices', () {
    List<GateFinding> check(Map<String, double> after,
            {Map<String, double> before = const {}, List<String> bad = const [], int matched = 90}) =>
        priceFindings(before: before, after: after, badPrices: bad, itemRows: 100, itemRowsMatched: matched);

    test('a price at or below zero stops the build', () {
      expect(check({'t i buy': 5}), isEmpty);
      expect(check({'t i buy': 0}).single.stops, isTrue);
      expect(check({'t i buy': 5}, bad: ['item X at terminal 3: price_buy -4']).single.message, contains('item X'));
    });

    test('fewer than 80% of item rows matched stops it', () {
      expect(check(const {}, matched: 80), isEmpty);
      expect(check(const {}, matched: 79).single.message, contains('79 of 100'));
    });

    test('a few prices moving 10x is the market, more than 5% is a broken feed', () {
      final before = {for (var i = 0; i < 100; i++) 't i$i buy': 100.0};
      Map<String, double> moved(int n, double to) =>
          {for (var i = 0; i < 100; i++) 't i$i buy': i < n ? to : 100.0};
      expect(check(moved(5, 2000), before: before), isEmpty);
      expect(check(moved(6, 2000), before: before).single.stops, isTrue);
      expect(check(moved(6, 5), before: before).single.stops, isTrue, reason: 'down counts too');
      expect(check(moved(50, 900), before: before), isEmpty, reason: '9x is not a jump');
    });
  });

  test('the report says pass or stop, why, and what changed', () {
    final stopped = renderReport(
      builds: [_build({'ships': 41}, version: '4.10.2-LIVE.2')],
      last: {UniversePart.game: _build({'ships': 299})},
      sim: const {'pilot DPS': (ships: 256, within1: 228, within5: 240)},
      lastSim: const {'pilot DPS': (ships: 256, within1: 228, within5: 240)},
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
      builds: [_build({'ships': 299})],
      last: const {},
      sim: const {},
      lastSim: null,
      questionsPassed: true,
      findings: const [],
    );
    expect(first, startsWith('# Corpus build: PASSED'));
    expect(first, contains('(first checked build)'));
    expect(first, contains('| ships | - | 299 | new |'));
  });
}
