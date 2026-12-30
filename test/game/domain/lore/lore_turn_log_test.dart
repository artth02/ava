import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_turn_log.dart';
import 'package:flutter_test/flutter_test.dart';

LoreTurnRecord turn(String q, LoreOutcome o, {int micro = 1, TurnVerdict? verdict}) => LoreTurnRecord(
      at: DateTime.fromMicrosecondsSinceEpoch(micro, isUtc: true),
      question: q,
      answer: o == LoreOutcome.notFound ? "I don't have that." : 'Fine.',
      outcome: o,
      mode: LoreReplyMode.template,
      understood: 'about: speed',
      verdict: verdict,
    );

void main() {
  test('a turn survives JSON, verdict and all', () {
    final t = turn('How fast is it?', LoreOutcome.answered, verdict: TurnVerdict.notRight);
    final back = LoreTurnRecord.fromJson(t.toJson());
    expect(back.question, t.question);
    expect(back.id, t.id);
    expect(back.outcome, LoreOutcome.answered);
    expect(back.verdict, TurnVerdict.notRight);
    expect(back.understood, 'about: speed');
  });

  test('an entry missing a required field is refused, not defaulted', () {
    expect(() => LoreTurnRecord.fromJson({'at': 1, 'question': 'x'}), throwsFormatException);
    expect(() => turn('  ', LoreOutcome.answered), throwsArgumentError);
  });

  test('not found, or marked not right, is a miss; a plain answer is not', () {
    expect(turn('a', LoreOutcome.notFound).isMiss, isTrue);
    expect(turn('a', LoreOutcome.answered, verdict: TurnVerdict.notRight).isMiss, isTrue);
    expect(turn('a', LoreOutcome.answered).isMiss, isFalse);
  });

  test('the memory log applies a rating to the turn it names', () async {
    final log = MemoryLoreTurnLog();
    await log.record(turn('one', LoreOutcome.answered, micro: 1));
    await log.record(turn('two', LoreOutcome.answered, micro: 2));
    await log.rate(2, TurnVerdict.notRight);
    await log.rate(99, TurnVerdict.notRight); // trimmed away: ignored
    final turns = await log.read();
    expect(turns.map((t) => t.verdict), [null, TurnVerdict.notRight]);
  });

  test('the summary counts, ranks repeated misses and writes corpus stubs', () {
    final s = TurnSummary([
      turn('Where is Zorg?', LoreOutcome.notFound, micro: 1),
      turn('where is  zorg?', LoreOutcome.notFound, micro: 2),
      turn('How fast is the Gladius?', LoreOutcome.answered, micro: 3),
      turn('Biggest ship?', LoreOutcome.answered, micro: 4, verdict: TurnVerdict.notRight),
    ]);
    expect(s.total, 4);
    expect(s.count(LoreOutcome.notFound), 2);
    expect(s.repeated.single.times, 2);
    expect(s.corpusStubs().map((c) => c['ask']), ['Where is Zorg?', 'Biggest ship?']);
    expect(s.corpusStubs().every((c) => c['gap'] == true), isTrue);
    expect(s.toMarkdown(), allOf(contains('4 turns'), contains('Missed more than once'), contains('Corpus stubs')));
  });
}
