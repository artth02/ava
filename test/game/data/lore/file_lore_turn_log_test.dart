import 'dart:io';

import 'package:ava/game/data/lore/file_lore_turn_log.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_turn_log.dart';
import 'package:flutter_test/flutter_test.dart';

LoreTurnRecord turn(int micro, [String? q]) => LoreTurnRecord(
      at: DateTime.fromMicrosecondsSinceEpoch(micro, isUtc: true),
      question: q ?? 'question $micro',
      answer: 'answer',
      outcome: LoreOutcome.answered,
      mode: LoreReplyMode.template,
    );

void main() {
  late Directory dir;
  late File file;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('ava_turn_log');
    file = File('${dir.path}/lore/turns.jsonl');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('turns come back in order, and nothing is read from a file that is not there', () async {
    final log = FileLoreTurnLog(file);
    expect(await log.read(), isEmpty);
    await log.record(turn(1));
    await log.record(turn(2));
    expect((await log.read()).map((t) => t.id), [1, 2]);
  });

  test('a rating is kept and applied on read; one for an unknown turn is ignored', () async {
    final log = FileLoreTurnLog(file);
    await log.record(turn(1));
    await log.rate(1, TurnVerdict.notRight);
    await log.rate(42, TurnVerdict.notRight);
    expect((await log.read()).single.verdict, TurnVerdict.notRight);
  });

  test('a line cut short by a crash, or one from a newer version, is skipped', () async {
    final log = FileLoreTurnLog(file);
    await log.record(turn(1));
    await file.writeAsString('{"at": 5, "question"\n{"at": 6, "question": "x", '
        '"answer": "a", "outcome": "somethingNew", "mode": "template"}\n',
        mode: FileMode.append);
    await log.record(turn(3));
    expect((await log.read()).map((t) => t.id), [1, 3]);
  });

  test('past its cap the oldest turns go and a rating survives the trim', () async {
    final log = FileLoreTurnLog(file, maxTurns: 10);
    for (var i = 1; i <= 30; i++) {
      await log.record(turn(i));
      if (i == 29) await log.rate(29, TurnVerdict.notRight);
    }
    final turns = await log.read();
    expect(turns.length, lessThanOrEqualTo(10 + 2));
    expect(turns.last.id, 30);
    expect(turns.firstWhere((t) => t.id == 29).verdict, TurnVerdict.notRight);
    expect(turns.first.id, greaterThan(15));
  });
}
