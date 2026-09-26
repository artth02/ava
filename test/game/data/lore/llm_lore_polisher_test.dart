import 'dart:convert';
import 'dart:math';

import 'package:ava/core/llm/chat_completion_client.dart';
import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/game/data/lore/llm_lore_polisher.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:flutter_test/flutter_test.dart';

const _panther = LoreCandidate(
  ref: EntityRef(kind: EntityKind.item, id: 'KLWE_LaserRepeater_S3', name: 'CF-337 Panther Repeater'),
  facts: {
    'class': 'laser repeater',
    'size': '3',
    'manufacturer': 'Klaus & Werner',
    'mass': '200 kg',
  },
);

Answer _massQuestion({Set<LoreAttribute> about = const {LoreAttribute.mass}}) => Answer(LoreContext(
      frame: QuestionFrame(
          rawText: "What's the mass of the Panther Repeater?",
          kind: QuestionKind.describe,
          attributes: about),
      candidates: const [_panther],
    ));

// The asked fact alone, no identity line.
const _draft = 'The CF-337 Panther Repeater weighs 200 kg.';

Success _says(String answer) => Success(content: answer, elapsed: Duration.zero);

LlmLorePolisher _polisher(FakeLlm llm) => LlmLorePolisher(
    llm: llm, builder: TemplateLoreSynthesizer(random: Random(1), withOpeners: false));

void main() {
  test('the builder drafts without an opener, and the draft is exactly the answer', () async {
    final draft = await TemplateLoreSynthesizer(random: Random(1), withOpeners: false)
        .synthesize(_massQuestion(), languageTag: 'en-US');
    expect(draft.answer, _draft);
  });

  test('a faithful rewording becomes the reply, with the draft kept for the trace', () async {
    final llm = FakeLlm(queue: [_says('The Panther Repeater comes in at 200 kg.')]);

    final reply = await _polisher(llm).synthesize(_massQuestion(), languageTag: 'en-US');

    expect(reply.mode, LoreReplyMode.polished);
    expect(reply.answer, 'The Panther Repeater comes in at 200 kg.',
        reason: 'dropping the "CF-337" code from the name drops no value');
    expect(reply.draft, _draft);
    expect(reply.usedFacts, contains('200 kg'), reason: 'facts come from the draft');
    final sent = llm.requests.single.messages.last.content;
    expect(sent, contains("QUESTION: What's the mass of the Panther Repeater?"));
    expect(sent, contains('DRAFT: $_draft'));
  });

  test('a closing offer is never sent to the LLM and comes back word for word', () async {
    const iron = LoreCandidate(ref: EntityRef(kind: EntityKind.commodity, id: 'Iron', name: 'Iron'));
    final sites = [
      for (var i = 0; i < kMaxPlacesNamed + 1; i++)
        MineSite(
            path: PlacePath.named(['Site $i', 'Pyro']),
            note: '',
            relativeYield: 40.0 - i,
            method: SiteMethod.ship),
    ];
    final decision = Answer(
        LoreContext(
          frame: const QuestionFrame(
              rawText: 'Where is iron?', kind: QuestionKind.describe, attributes: {LoreAttribute.location}),
          candidates: const [iron],
          mineSites: sites,
        ),
        offer: OfferActivity.mine);
    const body = 'Iron is mined by ship in Pyro. Richest: Site 0 in Pyro (~40%).';
    final llm = FakeLlm(queue: [_says('You can mine iron in Pyro, richest at Site 0 in Pyro (~40%).')]);

    final reply = await _polisher(llm).synthesize(decision, languageTag: 'en-US');

    final offer = offerText(OfferActivity.mine);
    expect(llm.requests.single.messages.last.content, allOf(contains('DRAFT: $body'), isNot(contains(offer))));
    expect(reply.mode, LoreReplyMode.polished);
    expect(reply.answer, 'You can mine iron in Pyro, richest at Site 0 in Pyro (~40%). $offer');
    expect(reply.followUp, offer);
    expect(reply.draft, '$body $offer');
  });

  test('an answer ordered around the pilot\'s place is never sent to the LLM: its tiers are '
      'the meaning (found live: "Closest to … Elsewhere in Stanton" became "The iron is near '
      'Stanton, where Lyria is at ~35%")', () async {
    const iron = LoreCandidate(ref: EntityRef(kind: EntityKind.commodity, id: 'Iron', name: 'Iron'));
    const stanton = PlaceNode(id: 'STANTON', name: 'Stanton', kind: 'system');
    final decision = Answer(LoreContext(
      frame: const QuestionFrame(
          rawText: 'Where is iron?', kind: QuestionKind.describe, attributes: {LoreAttribute.location}),
      candidates: const [iron],
      mineSites: const [
        MineSite(
            path: PlacePath([
              PlaceNode(id: 'lyr', name: 'Lyria', kind: 'moon'),
              PlaceNode(id: 'arc', name: 'ArcCorp', kind: 'planet'),
              stanton,
            ]),
            note: '',
            relativeYield: 34.8,
            method: SiteMethod.ship),
      ],
      origin: const PlacePath([stanton]),
    ));
    final llm = FakeLlm(queue: [_says('The iron is near Stanton, where Lyria is at ~35%.')]);

    final reply = await _polisher(llm).synthesize(decision, languageTag: 'en-US');

    expect(llm.requests, isEmpty);
    expect(reply.mode, LoreReplyMode.template);
    expect(reply.answer, 'In Stanton: Lyria near ArcCorp (~35%).');
    expect(reply.stages.last.label, 'Polish');
    expect(reply.stages.last.status, TraceStepStatus.skipped);
  });

  test('the polish is timed with the server\'s token counts, a rejected one too', () async {
    const timings = LlmTimings(
        cachedTokens: 400, promptTokens: 60, promptMs: 35, generatedTokens: 20, generationMs: 240);
    final kept = await _polisher(FakeLlm(queue: [
      const Success(
          content: 'The Panther Repeater comes in at 200 kg.', elapsed: Duration.zero, timings: timings),
    ])).synthesize(_massQuestion(), languageTag: 'en-US');
    expect([for (final s in kept.stages) s.label], ['Draft', 'Polish']);
    expect(kept.stages.last.detail, '60 prompt tok (400 cached) / 35 ms · 20 tok / 240 ms');

    final rejected = await _polisher(FakeLlm(queue: [
      const Success(content: 'It weighs 250 kg.', elapsed: Duration.zero, timings: timings),
    ])).synthesize(_massQuestion(), languageTag: 'en-US');
    expect(rejected.mode, LoreReplyMode.template);
    expect(rejected.stages.last.status, TraceStepStatus.error);
    expect(rejected.stages.last.detail, allOf(startsWith('rejected: '), endsWith('20 tok / 240 ms')));
  });

  group('guards: anything off and the draft is the reply', () {
    Future<LoreReply> polish(String answer) =>
        _polisher(FakeLlm(queue: [_says(answer)])).synthesize(_massQuestion(), languageTag: 'en-US');

    test('a number the draft never had', () async {
      final reply = await polish('The CF-337 Panther Repeater weighs 250 kg.');
      expect(reply.mode, LoreReplyMode.template);
      expect(reply.answer, _draft);
    });

    test('the asked value dropped', () async {
      expect((await polish('The CF-337 Panther Repeater is a laser repeater.')).mode,
          LoreReplyMode.template);
    });

    test('rambling well past the draft', () async {
      expect(
          (await polish('$_draft It is a truly excellent weapon, and I would happily mount it '
                  'on any size 3 hardpoint you have.'))
              .mode,
          LoreReplyMode.template);
    });

    test('a name the draft never had (an invented maker)', () async {
      final reply = await polish('The CF-337 Panther Repeater weighs 200 kg; Behring makes it.');
      expect(reply.mode, LoreReplyMode.template);
      expect(polishRejection(_draft, 'The CF-337 Panther Repeater weighs 200 kg; Behring makes it.',
              languageTag: 'en-US'),
          contains('Behring'));
    });

    test('a terse list turned into a spoken sentence is fine, a little longer or not', () {
      const list = 'Fastest light fighters: Arrow (1,236 m/s) and Gladius (1,193 m/s).';
      expect(
          polishRejection(list, 'The Arrow is the fastest at 1,236 m/s, then the Gladius at 1,193.',
              languageTag: 'en-US', question: 'Which light fighter is the fastest?'),
          isNull);
    });

    test('an em dash, or nothing at all', () async {
      expect((await polish('The CF-337 Panther Repeater — 200 kg, size 3.')).mode,
          LoreReplyMode.template);
      expect((await polish('   ')).mode, LoreReplyMode.template);
    });

    test('the call failing', () async {
      final down = FakeLlm(queue: [const Failure(ChatCompletionError.timeout, 'slow')]);
      expect((await _polisher(down).synthesize(_massQuestion(), languageTag: 'en-US')).answer,
          _draft);
    });
  });

  test('hedges, asks and not-founds are never sent to the LLM', () async {
    final llm = FakeLlm(queue: []);
    final polisher = _polisher(llm);

    final hedge = await polisher.synthesize(_massQuestion(about: {LoreAttribute.dps}),
        languageTag: 'en-US');
    expect(hedge.answer, startsWith("I don't have DPS data"));
    await polisher.synthesize(Ask(Facet.size, const ['1', '3'], _massQuestion().context),
        languageTag: 'en-US');
    await polisher.synthesize(NotFound(_massQuestion().context.frame), languageTag: 'en-US');

    expect(llm.requests, isEmpty);
  });

  group('polishRejection', () {
    test('digits inside a name the draft is about are not values — "CF-337" said as '
        '"the Panther Repeater" drops nothing', () {
      const draft = 'The CF-337 Panther Repeater has a range of 1,924 m.';
      const names = ['CF-337 Panther Repeater'];
      expect(
          polishRejection(draft, 'The Panther Repeater reaches 1,924 m.',
              languageTag: 'en-US', names: names),
          isNull);
      expect(polishRejection(draft, 'The Panther Repeater reaches 1,924 m.', languageTag: 'en-US'),
          contains('337'), reason: 'not named as an entity: the code counts');
      expect(
          polishRejection(draft, 'The CF-337 Panther Repeater reaches far.',
              languageTag: 'en-US', names: names),
          contains('1924'), reason: 'the asked value itself still has to stay');
    });

    test('numbers match across formatting and reply languages', () {
      const draft = 'The Gladius has a speed of 1,193 m/s max, 226 cruise.';
      expect(polishRejection(draft, 'Gladius tops out at 1193 m/s, 226 cruising.', languageTag: 'en-US'),
          isNull);
      expect(polishRejection(draft, 'Gladius tops out at 1193 m/s.', languageTag: 'en-US'),
          contains('226'), reason: 'the whole asked fact stays');
      expect(
          polishRejection(draft, 'O Gladius chega a 1.193 m/s, 226 em cruzeiro.', languageTag: 'pt-BR'),
          isNull);
      expect(numbersIn('545,6 DPS and 2, 3 or 4'), ['5456', '2', '3', '4']);
    });

    test('a non-English reply may run longer than the English draft', () {
      const draft = 'The Gladius weighs 20,000 kg.';
      const german = 'Die Gladius wiegt 20.000 kg, das ist ihr Gewicht.';
      expect(polishRejection(draft, german, languageTag: 'en-US'), isNotNull);
      expect(polishRejection(draft, german, languageTag: 'de-DE'), isNull);
    });
  });

  test('cleanPolish: the plain-text reply as one clean line', () {
    expect(cleanPolish('<think>\n\n</think>\n\nThe Gladius weighs 20 t.'), 'The Gladius weighs 20 t.');
    expect(cleanPolish('REPLY: "It weighs 200 kg."'), 'It weighs 200 kg.');
    expect(cleanPolish('It weighs\n200 kg.'), 'It weighs 200 kg.');
    expect(cleanPolish(jsonEncode({'answer': 'It weighs 200 kg.'})), 'It weighs 200 kg.',
        reason: 'a small model sometimes answers in JSON anyway');
  });

  test('a tie in the draft stays a tie: repeated values are counted (found live: '
      '"the heaviest is the Panther, 200 kg" hid a three-way tie)', () {
    const draft = 'Heaviest size 3 laser repeaters: A (200 kg), B (200 kg) and C (200 kg).';
    expect(
        polishRejection(draft, 'The heaviest size 3 laser repeater is A, 200 kg.',
            languageTag: 'en-US'),
        startsWith('dropped the asked value'));
  });

  test('an echoed question is cut from the front, and never allowed inside', () async {
    const question = "What's the mass of the Panther Repeater?";
    final llm = FakeLlm(queue: [
      _says('$question The Panther Repeater comes in at 200 kg.'),
    ]);
    final reply = await _polisher(llm).synthesize(_massQuestion(), languageTag: 'en-US');
    expect(reply.answer, 'The Panther Repeater comes in at 200 kg.');
    expect(
        polishRejection(_draft, 'So, what\'s the mass of the Panther Repeater? 200 kg, CF-337.',
            languageTag: 'en-US', question: question),
        'repeats the question');
  });
}
