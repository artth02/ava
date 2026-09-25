import 'dart:math';

import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:flutter_test/flutter_test.dart';

LoreCandidate _item() => const LoreCandidate(
      ref: EntityRef(kind: EntityKind.item, id: 'x', name: 'Panther Repeater'),
      facts: {'type': 'LaserRepeater', 'size': '3', 'grade': '1', 'manufacturer': 'K&W'},
      facetValues: {Facet.size: '3', Facet.grade: '1'},
    );

QuestionFrame _frame() =>
    const QuestionFrame(rawText: 'what size is the panther repeater', kind: QuestionKind.describe);

void main() {
  test('an Answer decision produces a mode=template, outcome=answered reply', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final ctx = LoreContext(frame: _frame(), candidates: [_item()]);
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');
    expect(reply.mode, LoreReplyMode.template);
    expect(reply.outcome, LoreOutcome.answered);
    expect(reply.answer, isNotEmpty);
    expect(reply.answer, contains('Panther Repeater'));
  });

  test('an Ask decision lists the options', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final ctx = LoreContext(frame: _frame(), candidates: [_item(), _item()]);
    final reply =
        await synth.synthesize(Ask(Facet.size, const ['1', '3'], ctx), languageTag: 'en-US');
    expect(reply.outcome, LoreOutcome.asked);
    expect(reply.answer, contains('1'));
    expect(reply.answer, contains('3'));
  });

  test('a Teach decision uses the facet explainer', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final ctx = LoreContext(frame: _frame());
    final reply = await synth.synthesize(Teach(Facet.size, ctx), languageTag: 'en-US');
    expect(reply.outcome, LoreOutcome.taught);
    expect(reply.answer, contains(kFacetExplainers[Facet.size]));
  });

  test('a NotFound decision says so plainly', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final reply =
        await synth.synthesize(NotFound(_frame()), languageTag: 'en-US');
    expect(reply.outcome, LoreOutcome.notFound);
    expect(reply.answer, isNotEmpty);
  });

  test('6 consecutive ASK replies yield at least 4 distinct openers, '
      'never repeating the previous one', () async {
    final synth = TemplateLoreSynthesizer(random: Random(7));
    final ctx = LoreContext(frame: _frame(), candidates: [_item(), _item()]);
    final openers = <String>[];
    for (var i = 0; i < 6; i++) {
      final reply =
          await synth.synthesize(Ask(Facet.size, const ['1', '3'], ctx), languageTag: 'en-US');
      // The opener is its own sentence: everything up to and including the
      // first ". ".
      final dot = reply.answer.indexOf('. ');
      openers.add(reply.answer.substring(0, dot + 1));
    }
    for (var i = 1; i < openers.length; i++) {
      expect(openers[i], isNot(openers[i - 1]));
    }
    expect(openers.toSet().length, greaterThanOrEqualTo(4));
  });

  test('no em dash anywhere in generated answers', () async {
    final synth = TemplateLoreSynthesizer(random: Random(3));
    final ctx = LoreContext(frame: _frame(), candidates: [_item()]);
    for (final decision in [
      Answer(ctx),
      Ask(Facet.size, const ['1', '3'], ctx),
      Teach(Facet.size, ctx),
      NotFound(_frame()),
    ]) {
      final reply = await synth.synthesize(decision, languageTag: 'en-US');
      expect(reply.answer, isNot(contains('—')), reason: reply.answer);
    }
  });

  test('a ship candidate reads as a natural sentence, with an article and '
      'the manufacturer', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    const ship = LoreCandidate(
      ref: EntityRef(kind: EntityKind.ship, id: 'x', name: 'Avenger Stalker'),
      facts: {
        'role': 'Interceptor',
        'manufacturer': 'Aegis',
        'crew': '1',
        'hardpoints': '1x S4 weapon',
      },
    );
    final ctx = LoreContext(frame: _frame(), candidates: [ship]);
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');
    expect(reply.answer, contains('Avenger Stalker is an interceptor from Aegis'));
    expect(reply.answer, contains('a crew of 1'));
    expect(reply.answer, contains('Hardpoints: 1x S4 weapon.'));
  });

  test('an item type is humanized, not the raw PascalCase DB value',
      () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    const item = LoreCandidate(
      ref: EntityRef(kind: EntityKind.item, id: 'x', name: '10-Series Greatsword'),
      facts: {'type': 'WeaponGun', 'size': '2', 'manufacturer': 'KnightBridge Arms'},
    );
    final ctx = LoreContext(frame: _frame(), candidates: [item]);
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');
    expect(reply.answer, contains('a gun'));
    expect(reply.answer, isNot(contains('WeaponGun')));
  });

  test('hedges when the question asks about something the candidate\'s '
      "facts don't cover, instead of silently answering something else",
      () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    const commodity = LoreCandidate(
      ref: EntityRef(kind: EntityKind.commodity, id: 'titanium', name: 'Titanium'),
      facts: {'name': 'Titanium', 'kind': 'trade'},
    );
    final frame = QuestionFrame(
      rawText: "what's the titanium radar code",
      kind: QuestionKind.describe,
      entityHits: const [
        EntityHit(
          ref: EntityRef(kind: EntityKind.commodity, id: 'titanium', name: 'Titanium'),
          score: 1,
          matchedText: 'titanium',
        ),
      ],
      descriptors: const ['titanium', 'radar', 'code'],
      attributes: const {LoreAttribute.radarSignature, LoreAttribute.scannerSignal},
    );
    final ctx = LoreContext(frame: frame, candidates: [commodity]);
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');

    // The honest admission leads and names the attribute that's missing —
    // for a rock, "radar" means its scanner signal, not a ship's signature.
    expect(reply.answer,
        startsWith("I don't have scanner signal data for Titanium."));
    expect(reply.answer, contains("It's a trade commodity."));
    // No "found it" opener in front of an admission of not finding it.
    for (final opener in const PhraseBank().answerOpeners) {
      expect(reply.answer, isNot(startsWith(opener)), reason: opener);
    }
  });

  test('a question naming an attribute the lexicon does not know gets the '
      'general description with a soft "not sure" lead-in', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    const commodity = LoreCandidate(
      ref: EntityRef(kind: EntityKind.commodity, id: 'titanium', name: 'Titanium'),
      facts: {'name': 'Titanium', 'kind': 'trade'},
    );
    final frame = QuestionFrame(
      rawText: "what's the titanium half-life",
      kind: QuestionKind.describe,
      entityHits: const [
        EntityHit(
          ref: EntityRef(kind: EntityKind.commodity, id: 'titanium', name: 'Titanium'),
          score: 1,
          matchedText: 'titanium',
        ),
      ],
      descriptors: const ['titanium', 'half', 'life'],
    );
    final ctx = LoreContext(frame: frame, candidates: [commodity]);
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');

    expect(reply.answer,
        "Not sure I have exactly that. Here's what I know: Titanium is a trade commodity.");
  });

  test('an attribute question answers that fact alone, in one sentence — no '
      'identity line, not the whole stat block (real feedback on "mass" and '
      '"range of the Panther Repeater")', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    const item = LoreCandidate(
      ref: EntityRef(kind: EntityKind.item, id: 'p', name: 'CF-337 Panther Repeater'),
      facts: {
        'type': 'WeaponGun',
        'class': 'laser repeater',
        'size': '3',
        'manufacturer': 'Klaus & Werner',
        'dps': '545.6',
        'mass': '200 kg',
        'rate of fire': '750 rpm',
        'range': '1924 m',
      },
    );
    final frame = QuestionFrame(
      rawText: "what's the mass of the panther repeater",
      kind: QuestionKind.describe,
      attributes: const {LoreAttribute.mass},
    );
    final reply = await synth.synthesize(
        Answer(LoreContext(frame: frame, candidates: const [item])),
        languageTag: 'en-US');

    expect(reply.answer, endsWith('The CF-337 Panther Repeater weighs 200 kg.'));
    expect(reply.answer, isNot(contains("It's a")));
    expect(reply.answer, isNot(contains('Klaus & Werner')));
    expect(reply.answer, isNot(contains('DPS')));
    expect(reply.answer, isNot(contains('1924')));
    expect(reply.usedFacts, contains('200 kg'));
    expect(reply.understood, contains('about: mass'));
  });

  test('a family attribute question compares across sizes instead of asking '
      '"which size?" when the answer is short', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    LoreCandidate gun(String size, String mass) => LoreCandidate(
          ref: EntityRef(kind: EntityKind.item, id: 's$size', name: 'Repeater S$size'),
          facts: {'size': size, 'mass': mass},
          facetValues: {Facet.size: size},
        );
    final frame = QuestionFrame(
      rawText: 'how heavy is a laser repeater',
      kind: QuestionKind.describe,
      entityHits: const [
        EntityHit(
          ref: EntityRef(kind: EntityKind.item, id: 'F', name: 'laser repeater'),
          family: 'F',
          score: 0.7,
          matchedText: 'laser repeater',
        ),
      ],
      attributes: const {LoreAttribute.mass},
    );
    final ctx = LoreContext(
      frame: frame,
      candidates: [gun('1', '120 kg'), gun('2', '160 kg'), gun('3', '200 kg')],
      missingFacets: const [Facet.size],
    );
    final decision = LoreSession().decide(frame, ctx);
    expect(decision, isA<Answer>());

    final reply = await synth.synthesize(decision, languageTag: 'en-US');
    expect(reply.answer, contains('Laser repeater mass by size: size 1 is 120 kg, '
        'size 2 is 160 kg and size 3 is 200 kg.'));
  });

  test('a location question lists the richest mine sites first, capped, with '
      'the rest summarised', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    const iron = LoreCandidate(
      ref: EntityRef(kind: EntityKind.commodity, id: 'Iron', name: 'Iron'),
      facts: {'name': 'Iron', 'kind': 'mineral'},
    );
    final sites = [
      for (var i = 0; i < 7; i++)
        MineSite(locationChain: ['Site $i', 'Pyro'], note: '', relativeYield: 40.0 - i),
    ];
    final frame = QuestionFrame(
      rawText: 'where is iron located',
      kind: QuestionKind.describe,
      attributes: const {LoreAttribute.location},
    );
    final reply = await synth.synthesize(
        Answer(LoreContext(frame: frame, candidates: const [iron], mineSites: sites)),
        languageTag: 'en-US');

    expect(reply.answer, contains('Iron can be mined at Site 0 in Pyro (~40%), '
        'Site 1 in Pyro (~39%)'));
    expect(reply.answer, contains('plus 2 more.'));
    expect(reply.answer, isNot(contains("I don't have")));
  });

  test('does not hedge when the leftover word is just a fact key the '
      'candidate does have (e.g. "dps")', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final frame = QuestionFrame(
      rawText: 'what dps does the panther repeater have',
      kind: QuestionKind.stats,
      entityHits: const [
        EntityHit(
          ref: EntityRef(kind: EntityKind.item, id: 'x', name: 'Panther Repeater'),
          score: 1,
          matchedText: 'panther repeater',
        ),
      ],
      descriptors: const ['dps', 'panther', 'repeater'],
    );
    const item = LoreCandidate(
      ref: EntityRef(kind: EntityKind.item, id: 'x', name: 'Panther Repeater'),
      facts: {
        'type': 'LaserRepeater',
        'size': '3',
        'grade': '1',
        'manufacturer': 'K&W',
        'dps': '545.6',
      },
    );
    final ctx = LoreContext(frame: frame, candidates: [item]);
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');

    expect(reply.answer, isNot(contains("isn't something I have on file")));
  });

  test('does not hedge on "components" once the ship\'s loadout fact is '
      'present — the alias table recognises it as the same thing',
      () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final frame = QuestionFrame(
      rawText: 'what components does the shiv have',
      kind: QuestionKind.loadout,
      entityHits: const [
        EntityHit(
          ref: EntityRef(kind: EntityKind.ship, id: 'shiv', name: 'Shiv'),
          score: 1,
          matchedText: 'shiv',
        ),
      ],
      descriptors: const ['components', 'shiv'],
    );
    const ship = LoreCandidate(
      ref: EntityRef(kind: EntityKind.ship, id: 'shiv', name: 'Shiv'),
      facts: {
        'role': 'Heavy Fighter',
        'loadout': 'hardpoint_gun: Some Gun',
      },
    );
    final ctx = LoreContext(frame: frame, candidates: [ship]);
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');

    expect(reply.answer, isNot(contains("I don't have")));
    expect(reply.answer, contains('The Shiv comes with hardpoint_gun: Some Gun.'));
  });

  test('does not hedge on "radar signature" for a commodity once its '
      'scanner-signal fact is present — the real "radar signature of iron" '
      'complaint, now backed by real mining data', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final frame = QuestionFrame(
      rawText: "what's the radar signature for iron",
      kind: QuestionKind.stats,
      entityHits: const [
        EntityHit(
          ref: EntityRef(kind: EntityKind.commodity, id: 'iron', name: 'Iron'),
          score: 1,
          matchedText: 'iron',
        ),
      ],
      descriptors: const ['radar', 'signature', 'iron'],
    );
    const commodity = LoreCandidate(
      ref: EntityRef(kind: EntityKind.commodity, id: 'iron', name: 'Iron'),
      facts: {'kind': 'mineral', 'scanner signal': '4300'},
    );
    final ctx = LoreContext(frame: frame, candidates: [commodity]);
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');

    expect(reply.answer, isNot(contains("isn't something I have on file")));
    expect(reply.answer, contains('Scanner signal: 4300.'));
  });

  test('does not hedge on "scanner code" either — same fact, another real '
      'phrasing the user actually used', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final frame = QuestionFrame(
      rawText: "what's iron scanner code",
      kind: QuestionKind.describe,
      entityHits: const [
        EntityHit(
          ref: EntityRef(kind: EntityKind.commodity, id: 'iron', name: 'Iron'),
          score: 1,
          matchedText: 'iron',
        ),
      ],
      descriptors: const ['iron', 'scanner', 'code'],
    );
    const commodity = LoreCandidate(
      ref: EntityRef(kind: EntityKind.commodity, id: 'iron', name: 'Iron'),
      facts: {'kind': 'mineral', 'scanner signal': '4270'},
    );
    final ctx = LoreContext(frame: frame, candidates: [commodity]);
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');

    expect(reply.answer, isNot(contains("isn't something I have on file")));
  });

  test('falls back to the top passage body when nothing structured matched '
      '(no candidates, stock, listings or mine sites)', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final ctx = LoreContext(
      frame: _frame(),
      passages: const [
        LorePassage(
          chunkId: 1,
          title: 'Stanton',
          body: 'Stanton is the system where most trade routes converge.',
          sourceRef: 'galactapedia:stanton',
          license: 'wiki',
          score: 0.9,
          kind: 'prose',
        ),
      ],
    );
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');
    expect(reply.answer,
        contains('Stanton is the system where most trade routes converge.'));
    expect(reply.answer, isNot(endsWith(' ')));
  });

  test('a prose (galactapedia) passage answers directly, no "inexact match" '
      'caveat — it has no structured table to have missed, this is the '
      'by-design whole-record case, not a substitution', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final ctx = LoreContext(
      frame: _frame(),
      passages: const [
        LorePassage(
          chunkId: 1,
          title: 'Vanduul',
          body: 'The Vanduul are a warlike alien species.',
          sourceRef: 'galactapedia:vanduul',
          license: 'wiki',
          score: 0.95,
          kind: 'prose',
        ),
      ],
    );
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');
    expect(reply.answer, isNot(contains("I don't have an exact match")));
  });

  test('a zero-candidate passage fallback is flagged as an inexact match, '
      'not presented as a direct answer to the thing asked — found live: '
      '"Tarantula GT-220" (not a real item) silently answered with the '
      'unrelated "Tarantula GT-870" instead', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final ctx = LoreContext(
      frame: _frame(),
      passages: const [
        LorePassage(
          chunkId: 1,
          title: 'Tarantula GT-870',
          body: 'Tarantula GT-870 Mark 1 Cannon. WeaponGun (Gun), size 1.',
          sourceRef: 'game-data',
          license: 'game-data',
          score: 0.6,
          kind: 'item',
        ),
      ],
    );
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');
    expect(reply.answer, startsWith("I don't have an exact match for that."));
    expect(reply.answer, contains('Tarantula GT-870 Mark 1 Cannon'));
  });

  group('ranked answers', () {
    Future<String> answer(Ranking r, LoreContext Function(QuestionFrame f) ctx) async {
      final frame = QuestionFrame(rawText: 'q', kind: QuestionKind.describe, ranking: r);
      final reply = await TemplateLoreSynthesizer(random: Random(1))
          .synthesize(Answer(ctx(frame)), languageTag: 'en-US');
      return reply.answer;
    }

    LoreCandidate ship(String name, String value) => LoreCandidate(
        ref: EntityRef(kind: EntityKind.ship, id: name, name: name), rankValue: value);

    test('a superlative naming its attribute heads the list with that word', () async {
      final text = await answer(
          const Ranking(LoreAttribute.speed, RankOrder.highest, word: 'fastest', implied: true),
          (f) => LoreContext(frame: f, rankScope: 'light fighters', candidates: [
                ship('Arrow', '1,236 m/s'),
                ship('Gladius', '1,193 m/s'),
              ]));
      expect(text, endsWith('Fastest light fighters: Arrow (1,236 m/s) and Gladius (1,193 m/s).'));
    });

    test('a generic superlative names the attribute; "best" reads as "highest"', () async {
      final text = await answer(
          const Ranking(LoreAttribute.shield, RankOrder.highest, word: 'best'),
          (f) => LoreContext(frame: f, rankScope: 'ships', candidates: [ship('Idris', '90,000 HP')]));
      expect(text, endsWith('Ships with the highest shield: Idris (90,000 HP).'));
    });

    test('nothing to rank is said plainly, with no cheerful opener', () async {
      final text = await answer(
          const Ranking(LoreAttribute.mass, RankOrder.highest, word: 'heaviest', implied: true),
          (f) => LoreContext(frame: f, rankScope: 'ships'));
      expect(text, "I don't have mass data for ships.");
    });

    test('place rankings name the place and its system, never the raw terminal', () async {
      const agricium = LoreCandidate(
          ref: EntityRef(kind: EntityKind.commodity, id: 'Agricium', name: 'Agricium'));
      final sell = await answer(
          const Ranking(LoreAttribute.price, RankOrder.highest, word: 'most', side: PriceSide.sell),
          (f) => LoreContext(frame: f, candidates: const [agricium], listings: const [
                ShopListing(
                    shopName: 'Admin - Stanton Gateway (Nyx)',
                    locationChain: ['Stanton Gateway', 'Nyx'],
                    priceSell: 10000),
              ]));
      expect(sell, endsWith('Best places to sell Agricium: Stanton Gateway in Nyx (10,000 aUEC).'));

      final mine = await answer(
          const Ranking(LoreAttribute.location, RankOrder.highest, word: 'best'),
          (f) => LoreContext(frame: f, candidates: const [agricium], mineSites: const [
                MineSite(locationChain: ['Bloom', 'Pyro'], note: '', relativeYield: 35),
              ]));
      expect(mine, endsWith('Best places to mine Agricium: Bloom in Pyro (~35%).'));
    });
  });

  group('a group of variants ("the Hornet")', () {
    const hornet = EntityHit(
      ref: EntityRef(kind: EntityKind.ship, id: 'group:ship:hornet', name: 'Hornet'),
      family: 'group:ship:hornet',
      score: 0.7,
      matchedText: 'hornet',
    );
    LoreCandidate variant(String name, int ir, int idle, int max) {
      final measures = {
        Measure.emissionIr: MeasureValue.number(ir.toDouble()),
        Measure.emissionEmIdle: MeasureValue.number(idle.toDouble()),
        Measure.emissionEmMax: MeasureValue.number(max.toDouble()),
      };
      return LoreCandidate(
        ref: EntityRef(kind: EntityKind.ship, id: name, name: name),
        facts: {
          'manufacturer': 'Anvil Aerospace',
          ...measureFacts(measures, [LoreAttribute.radarSignature]),
          'loadout': 'the $name guns',
        },
        measures: measures,
      );
    }

    final seven = [
      variant('F7A Hornet Mk I', 5459, 18288, 36933),
      variant('F7A Hornet Mk II', 9652, 27541, 45079),
      variant('F7C Hornet Mk I', 5215, 14253, 32898),
      variant('F7C Hornet Mk II', 8252, 30708, 48246),
      variant('F7C Hornet Wildfire Mk I', 4920, 16170, 34815),
      variant('F7C-M Super Hornet Mk II', 9169, 23171, 40709),
      variant('F7C-S Hornet Ghost Mk II', 1693, 6083, 11123),
    ];
    Future<String> ask(String question, Set<LoreAttribute> about, List<LoreCandidate> ships) async {
      final frame = QuestionFrame(
          rawText: question,
          kind: QuestionKind.describe,
          entityHits: const [hornet],
          attributes: about);
      final reply = await TemplateLoreSynthesizer(withOpeners: false)
          .synthesize(Answer(LoreContext(frame: frame, candidates: ships)), languageTag: 'en-US');
      return reply.answer;
    }

    test('more values than a comparison can list: the spread, then an invite to '
        'name one — no "no scanner signal data" for a ship', () async {
      expect(
          await ask("What's the Hornet's radar signature?",
              {LoreAttribute.radarSignature, LoreAttribute.scannerSignal}, seven),
          'Across 7 Hornet variants, radar signature runs IR 1,693-9,652, EM 6,083-48,246. '
          'Name one, like the F7A Hornet Mk I, for its exact numbers.');
    });

    test('a stat with no single range says it differs', () async {
      expect(await ask("What's the Hornet's loadout?", {LoreAttribute.loadout}, seven),
          'Hornet loadout differs across 7 variants. '
          'Name one, like the F7A Hornet Mk I, for its exact numbers.');
    });

    test('a short group is still compared value by value', () async {
      final answer = await ask("What's the Hornet's radar signature?",
          {LoreAttribute.radarSignature}, seven.take(3).toList());
      expect(answer, startsWith('Hornet radar signature: IR 5,459'));
      expect(answer, isNot(contains('Name one')));
    });

    test('"Tell me about the Hornet" names the variants instead of describing 7', () async {
      expect(await ask('Tell me about the Hornet', const {}, seven),
          'The Hornet comes in 7 variants: F7A Hornet Mk I, F7C Hornet Mk I, F7A Hornet Mk II, '
          'F7C Hornet Mk II, F7C Hornet Wildfire Mk I, plus 2 more. Name one for details.');
    });
  });

  group('price lines', () {
    const titan = LoreCandidate(
      ref: EntityRef(kind: EntityKind.ship, id: 'AEGS_Avenger_Titan', name: 'Avenger Titan'),
      facts: {'role': 'Light Freight'},
    );
    const listings = [
      ShopListing(
          shopName: "Teach's Ship Shop - Levski",
          locationChain: ['Levski', 'Delamar', 'Nyx'],
          priceBuy: 1358280),
      ShopListing(
          shopName: 'New Deal - Teasa Spaceport - Lorville',
          locationChain: ['Lorville', 'Hurston', 'Stanton'],
          priceBuy: 1290370),
      ShopListing(
          shopName: "Teach's Rentals - Levski",
          locationChain: ['Levski', 'Delamar', 'Nyx'],
          priceRent: 27166),
      ShopListing(
          shopName: 'Traveler Rentals - Area 18',
          locationChain: ['Area18', 'ArcCorp', 'Stanton'],
          priceRent: 27166),
    ];
    Future<String> ask(String q, PriceSide side,
        {LoreCandidate subject = titan, List<ShopListing> at = listings}) async {
      final frame = QuestionFrame(
          rawText: q,
          kind: QuestionKind.describe,
          attributes: const {LoreAttribute.price},
          priceSide: side);
      final reply = await TemplateLoreSynthesizer(withOpeners: false).synthesize(
          Answer(LoreContext(frame: frame, candidates: [subject], listings: at)),
          languageTag: 'en-US');
      return reply.answer;
    }

    test('the asked side first, cheapest place first, then renting — places, '
        'not raw terminal names', () async {
      expect(await ask('How much is the Avenger Titan?', PriceSide.buy),
          'You can buy it at Lorville in Stanton (1,290,370 aUEC) and Levski in Nyx (1,358,280 aUEC). '
          'You can rent it at Levski in Nyx (27,166 aUEC) and Area18 in Stanton (27,166 aUEC).');
    });

    test('asked to rent: renting leads', () async {
      expect(await ask('Where can I rent an Avenger Titan?', PriceSide.rent),
          startsWith('You can rent it at Levski in Nyx (27,166 aUEC)'));
    });

    test('a terminal that only buys from the pilot is a place to sell — the old '
        'line read "You can buy it at … (sells 150,000 aUEC)"', () async {
      const quantainium = LoreCandidate(
          ref: EntityRef(kind: EntityKind.commodity, id: 'Quantanium', name: 'Quantainium'));
      final answer = await ask('How much is Quantainium?', PriceSide.buy, subject: quantainium, at: const [
        ShopListing(shopName: 'Admin - Levski', locationChain: ['Levski', 'Nyx'], priceSell: 140000),
        ShopListing(shopName: 'Admin - Ruin Station', locationChain: ['Ruin Station', 'Pyro'], priceSell: 130000),
        ShopListing(shopName: 'Fallow Field', locationChain: ['Fallow Field', 'Pyro'], priceSell: 170000),
        ShopListing(shopName: 'Canard View', locationChain: ['Canard View', 'Pyro'], priceSell: 170000),
      ]);
      expect(answer,
          'You can sell it at Fallow Field in Pyro (170,000 aUEC), Canard View in Pyro (170,000 aUEC), '
          'Levski in Nyx (140,000 aUEC), plus 1 more.');
    });
  });

  group('a missile answers "damage" and "speed" with its own stats', () {
    Future<String> ask(Map<String, String> facts, Set<LoreAttribute> about) async {
      final frame = QuestionFrame(rawText: 'x', kind: QuestionKind.describe, attributes: about);
      final missile = LoreCandidate(
        ref: const EntityRef(kind: EntityKind.item, id: 'm', name: 'Assailant IV Missile'),
        facts: {'type': 'Missile', 'class': 'missile', ...facts},
      );
      final reply = await TemplateLoreSynthesizer(withOpeners: false)
          .synthesize(Answer(LoreContext(frame: frame, candidates: [missile])), languageTag: 'en-US');
      return reply.answer;
    }

    const damage = {LoreAttribute.dps, LoreAttribute.missileDamage};

    test('its damage, lock and tracking', () async {
      expect(await ask({'missile damage': '7,400', 'lock time': '1.3 s', 'tracking': 'cross-section'},
              {...damage, LoreAttribute.lockTime, LoreAttribute.tracking}),
          'The Assailant IV Missile deals 7,400 damage, locks on in 1.3 s and tracks '
          'cross-section signatures.');
    });

    test('no damage on file names the missile\'s stat, not DPS', () async {
      expect(await ask(const {}, damage), startsWith("I don't have damage data for the Assailant"));
    });

    test('a missile\'s speed', () async {
      expect(await ask({'missile speed': '686 m/s'}, {LoreAttribute.speed, LoreAttribute.missileSpeed}),
          'The Assailant IV Missile has a speed of 686 m/s.');
    });
  });

  test('rarity reads as a word ("Quantainium is legendary.")', () async {
    final frame = QuestionFrame(
        rawText: "what's the rarity of quantainium",
        kind: QuestionKind.describe,
        attributes: const {LoreAttribute.rarity});
    const ore = LoreCandidate(
      ref: EntityRef(kind: EntityKind.commodity, id: 'Quantanium', name: 'Quantainium'),
      facts: {'kind': 'mineral', 'rarity': 'Legendary'},
    );
    final reply = await TemplateLoreSynthesizer(withOpeners: false)
        .synthesize(Answer(LoreContext(frame: frame, candidates: const [ore])), languageTag: 'en-US');
    expect(reply.answer, 'Quantainium is legendary.');
  });
}
