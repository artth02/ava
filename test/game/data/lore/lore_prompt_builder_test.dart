import 'package:ava/game/data/lore/lore_prompt_builder.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:flutter_test/flutter_test.dart';

QuestionFrame _frame() =>
    const QuestionFrame(rawText: 'what size is the panther repeater', kind: QuestionKind.describe);

LoreCandidate _item() => const LoreCandidate(
      ref: EntityRef(kind: EntityKind.item, id: 'x', name: 'Panther Repeater'),
      facts: {'type': 'LaserRepeater', 'size': '3'},
    );

void main() {
  const builder = LorePromptBuilder();

  test('the system prompt is byte-identical across builds for one language', () {
    final a = builder.systemPrompt('en-US');
    final b = builder.systemPrompt('en-US');
    expect(a, b);
  });

  test('the language line names both the language and the BCP-47 tag', () {
    expect(builder.systemPrompt('en-US'), contains('English (en-US)'));
    expect(builder.systemPrompt('pt-BR'), contains('Portuguese (pt-BR)'));
  });

  test('every candidate fact line appears in the FACTS block', () {
    final ctx = LoreContext(frame: _frame(), candidates: [_item()]);
    final messages = builder.build(Answer(ctx), languageTag: 'en-US');
    final user = messages.last.content;
    expect(user, contains('item Panther Repeater'));
    expect(user, contains('type LaserRepeater'));
    expect(user, contains('size 3'));
  });

  test('an attribute question sends only identity + the asked fact, and says '
      'what was asked — a small model follows a short FACTS block better', () {
    const frame = QuestionFrame(
      rawText: 'what is the mass of the panther repeater',
      kind: QuestionKind.describe,
      attributes: {LoreAttribute.mass},
    );
    const item = LoreCandidate(
      ref: EntityRef(kind: EntityKind.item, id: 'x', name: 'Panther Repeater'),
      facts: {'type': 'WeaponGun', 'size': '3', 'dps': '545.6', 'mass': '200 kg'},
    );
    final ctx = LoreContext(
      frame: frame,
      candidates: const [item],
      listings: const [ShopListing(shopName: "Dumper's Depot", priceBuy: 1500)],
    );
    final user = builder.build(Answer(ctx), languageTag: 'en-US').last.content;
    expect(user, contains('ASKED ABOUT: mass'));
    expect(user, contains('mass 200 kg'));
    expect(user, contains('size 3'));
    expect(user, isNot(contains('dps')));
    expect(user, isNot(contains('sold at')));
    expect(user, contains('leading with the ASKED ABOUT facts'));
  });

  test('a location question sends mine sites by place name, richest first', () {
    const frame = QuestionFrame(
      rawText: 'where is iron located',
      kind: QuestionKind.describe,
      attributes: {LoreAttribute.location},
    );
    final ctx = LoreContext(
      frame: frame,
      candidates: const [
        LoreCandidate(
          ref: EntityRef(kind: EntityKind.commodity, id: 'Iron', name: 'Iron'),
          facts: {'kind': 'mineral'},
        ),
      ],
      mineSites: const [
        MineSite(locationChain: ['Bloom', 'Pyro'], note: 'n', relativeYield: 35),
      ],
    );
    final user = builder.build(Answer(ctx), languageTag: 'en-US').last.content;
    expect(user, contains('mined at: Bloom, Pyro (~35%)'));
  });

  test('MODE and TASK match an Answer decision', () {
    final ctx = LoreContext(frame: _frame(), candidates: [_item()]);
    final user = builder.build(Answer(ctx), languageTag: 'en-US').last.content;
    expect(user, contains('MODE: ANSWER'));
    expect(user, contains('TASK: Answer the question'));
  });

  test('MODE, OPTIONS and TASK match an Ask decision', () {
    final ctx = LoreContext(frame: _frame(), candidates: [_item(), _item()]);
    final user = builder
        .build(Ask(Facet.size, const ['1', '3'], ctx), languageTag: 'en-US')
        .last
        .content;
    expect(user, contains('MODE: ASK size'));
    expect(user, contains('OPTIONS: 1, 3'));
    expect(user, contains('TASK: Ask which size'));
  });

  test('MODE and TASK match a Teach decision', () {
    final ctx = LoreContext(frame: _frame(), candidates: [_item(), _item()]);
    final user = builder.build(Teach(Facet.size, ctx), languageTag: 'en-US').last.content;
    expect(user, contains('MODE: TEACH size'));
    expect(user, contains('TASK: Explain what size means'));
  });

  test('MODE and TASK match a NotFound decision', () {
    final user = builder.build(NotFound(_frame()), languageTag: 'en-US').last.content;
    expect(user, contains('MODE: NOT_FOUND'));
    expect(user, contains("isn't in the corpus"));
  });

  test('RECENT carries only the last two turns', () {
    LoreTurn turn(String q) => LoreTurn(
          question: q,
          reply: const LoreReply(
              answer: 'a', languageTag: 'en-US', mode: LoreReplyMode.template,
              outcome: LoreOutcome.answered),
          at: DateTime(2026),
        );
    final ctx = LoreContext(frame: _frame(), candidates: [_item()]);
    final history = [turn('q1'), turn('q2'), turn('q3')];
    final user =
        builder.build(Answer(ctx), languageTag: 'en-US', history: history).last.content;
    expect(user, isNot(contains('q1 ->')));
    expect(user, contains('q2 ->'));
    expect(user, contains('q3 ->'));
  });

  test('factLines matches exactly what the FACTS block sends', () {
    final ctx = LoreContext(frame: _frame(), candidates: [_item()]);
    final decision = Answer(ctx);
    final lines = builder.factLines(decision);
    final user = builder.build(decision, languageTag: 'en-US').last.content;
    for (final line in lines) {
      expect(user, contains('- $line'));
    }
  });
}
