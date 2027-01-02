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
    expect(reply.answer, isNot(contains('Hardpoints')), reason: 'a short line, not the specs');

    final stats = await synth.synthesize(
        Answer(LoreContext(
            frame: const QuestionFrame(rawText: 'stats of the stalker', kind: QuestionKind.stats),
            candidates: const [ship])),
        languageTag: 'en-US');
    expect(stats.answer, contains('Hardpoints: 1x S4 weapon.'));
    final asked = await synth.synthesize(
        Answer(LoreContext(
            frame: const QuestionFrame(
                rawText: 'stats of the stalker', kind: QuestionKind.stats, descriptors: ['stats']),
            candidates: const [ship])),
        languageTag: 'en-US');
    expect(asked.answer, isNot(contains('Not sure')), reason: '"stats" is what was answered');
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
    expect(reply.answer, contains('10-Series Greatsword is a size 2 gun from KnightBridge Arms.'));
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

  group('a question about what is at a place', () {
    Future<LoreReply> ask(LoreCandidate place, {String raw = 'what do we have there?'}) {
      final synth = TemplateLoreSynthesizer(random: Random(1));
      final frame = QuestionFrame(
        rawText: raw,
        kind: QuestionKind.describe,
        entityHits: [EntityHit(ref: place.ref, score: 1, matchedText: place.ref.name.toLowerCase())],
        descriptors: const ['have'],
      );
      return synth.synthesize(Answer(LoreContext(frame: frame, candidates: [place])), languageTag: 'en-US');
    }

    LoreCandidate planet(Map<String, String> more) => LoreCandidate(
          ref: const EntityRef(kind: EntityKind.location, id: 'nyx_i', name: 'Nyx I'),
          facts: {
            'name': 'Nyx I',
            'kind': 'planet',
            'about': 'Nyx I is a coreless planet nearest the sun, now being terraformed.',
            ...more,
          },
        );

    test('with nothing listed there says it is all it has, and what is missing', () async {
      final reply = await ask(planet(const {}));
      expect(reply.answer,
          "That's all I have on Nyx I: Nyx I is a coreless planet nearest the sun, now being "
          'terraformed. No cities, moons, ores or shops are listed.');
      expect(reply.answer, isNot(contains('Not sure')));
    });

    test('names what a moon, a system and a station could list', () async {
      LoreCandidate of(String kind) => LoreCandidate(
            ref: EntityRef(kind: EntityKind.location, id: kind, name: 'Place'),
            facts: {'name': 'Place', 'kind': kind},
          );
      expect((await ask(of('moon'))).answer, endsWith('No outposts, ores or shops are listed.'));
      expect((await ask(of('system'))).answer, endsWith('No planets, belts or shops are listed.'));
      expect((await ask(of('station'))).answer, endsWith('No ores or shops are listed.'));
    });

    test('a place that lists things keeps the soft "not sure"', () async {
      final reply = await ask(planet(const {'there': 'It has Lorville and 4 moons.'}));
      expect(reply.answer, startsWith("Not sure I have exactly that. Here's what I know: "));
      expect(reply.answer, contains('It has Lorville and 4 moons.'));
    });

    test('an article the question names is more on file: no "that is all"', () async {
      final synth = TemplateLoreSynthesizer(random: Random(1));
      final place = planet(const {});
      final frame = QuestionFrame(
        rawText: 'What happened at Nyx I Landing?',
        kind: QuestionKind.describe,
        entityHits: [EntityHit(ref: place.ref, score: 1, matchedText: 'nyx i')],
        descriptors: const ['happened', 'landing'],
      );
      const article = LorePassage(
        chunkId: 9,
        title: 'Nyx I Landing',
        body: 'The landing went badly.',
        sourceRef: 'galactapedia:9',
        license: 'cig-text',
        score: 0.8,
        kind: 'prose',
      );
      final reply = await synth.synthesize(
          Answer(LoreContext(frame: frame, candidates: [place], passages: const [article])),
          languageTag: 'en-US');
      expect(reply.answer, startsWith("Not sure I have exactly that."));
      expect(reply.answer, isNot(contains("That's all I have")));
    });

    test('only for a question about what is there: anything else keeps the soft "not sure"', () async {
      final place = planet(const {});
      for (final (raw, words) in [
        ('Who ordered Nyx I to be bombed?', ['ordered', 'bombed']),
        ('What is the weather like at Nyx I?', ['weather', 'like']),
        ('Is Nyx I dangerous?', ['dangerous']),
      ]) {
        final synth = TemplateLoreSynthesizer(random: Random(1));
        final frame = QuestionFrame(
          rawText: raw,
          kind: QuestionKind.describe,
          entityHits: [EntityHit(ref: place.ref, score: 1, matchedText: 'nyx i')],
          descriptors: words,
        );
        final reply = await synth.synthesize(
            Answer(LoreContext(frame: frame, candidates: [place])),
            languageTag: 'en-US');
        expect(reply.answer, startsWith('Not sure I have exactly that.'), reason: raw);
        expect(reply.answer, isNot(contains("That's all I have")), reason: raw);
      }
    });

    test('is still never polished or taken for a finding', () async {
      expect((await ask(planet(const {}))).hedged, isTrue);
    });
  });

  test('a gun with sustained DPS says DPS once in its stat line', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    const item = LoreCandidate(
      ref: EntityRef(kind: EntityKind.item, id: 'p', name: 'CF-337 Panther Repeater'),
      facts: {'type': 'WeaponGun', 'class': 'laser repeater', 'dps': '545.6 DPS (278.9 sustained)'},
    );
    final frame = QuestionFrame(rawText: 'tell me about the panther repeater', kind: QuestionKind.describe);
    final reply = await synth.synthesize(
        Answer(LoreContext(frame: frame, candidates: const [item])),
        languageTag: 'en-US');
    expect(reply.answer, contains('laser repeater: 545.6 DPS.'));
    expect(reply.answer, isNot(contains('sustained')));

    final stats = await synth.synthesize(
        Answer(LoreContext(
            frame: const QuestionFrame(rawText: 'panther stats', kind: QuestionKind.stats),
            candidates: const [item])),
        languageTag: 'en-US');
    expect(stats.answer, contains('It deals 545.6 DPS (278.9 sustained).'));
    expect(stats.answer, isNot(contains('sustained) DPS')));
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

  group('where is it: mine sites', () {
    const iron = LoreCandidate(
      ref: EntityRef(kind: EntityKind.commodity, id: 'Iron', name: 'Iron'),
      facts: {'name': 'Iron', 'kind': 'mineral'},
    );
    PlacePath path(List<(String, String)> nodes) =>
        PlacePath([for (final (name, kind) in nodes) PlaceNode(id: name, name: name, kind: kind)]);
    const stanton = ('Stanton', 'system');
    const pyro = ('Pyro', 'system');
    const hurston = ('Hurston', 'planet');
    MineSite site(List<(String, String)> nodes, double pct) => MineSite(
        path: path(nodes), note: 'Ship mining, ~$pct% relative yield.', relativeYield: pct,
        method: SiteMethod.ship);
    // Live iron, trimmed: moons under their planet, fields under the system.
    final sites = [
      site([('Adir', 'moon'), ('Pyro V', 'planet'), pyro], 43.5),
      site([('Bloom', 'planet'), pyro], 35.0),
      site([('Magda', 'moon'), hurston, stanton], 34.8),
      site([('Lyria', 'moon'), ('ArcCorp', 'planet'), stanton], 34.8),
      site([('Calliope', 'moon'), ('MicroTech', 'planet'), stanton], 32.7),
      site([('Aaron Halo', 'asteroid_belt'), stanton], 10.3),
      site([('L-Point Field (Type B)', 'lagrange_field'), stanton], 17.9),
    ];
    const frame = QuestionFrame(
      rawText: 'where is iron located',
      kind: QuestionKind.describe,
      attributes: {LoreAttribute.location},
    );
    Future<LoreReply> answer(List<MineSite> at, {PlacePath? origin, OfferActivity? offer}) =>
        TemplateLoreSynthesizer(random: Random(1), withOpeners: false).synthesize(
            Answer(LoreContext(frame: frame, candidates: const [iron], mineSites: at, origin: origin),
                offer: offer),
            languageTag: 'en-US');

    test('a short list names every site, richest first, with the method', () async {
      final reply = await answer(sites.take(2).toList());
      expect(reply.answer, 'Iron can be mined by ship at Adir in Pyro (~44%) and Bloom in Pyro (~35%).');
    });

    test('a place got more than one way names every way ("by ship or ROC")', () async {
      final reply = await answer([
        MineSite(
            path: path([('Aberdeen', 'moon'), hurston, stanton]),
            note: '',
            relativeYield: 20,
            method: SiteMethod.ship,
            alsoBy: const {SiteMethod.roc}),
      ]);
      expect(reply.answer, contains('mined by ship or ROC'));
    });

    test('a long list becomes an overview: systems by count, kinds of place, the richest',
        () async {
      final reply = await answer(sites);
      expect(
          reply.answer,
          'Iron is mined by ship in Stanton and Pyro, on moons and planets, in asteroid '
          'fields and at Lagrange points. Richest: Adir in Pyro (~44%).');
    });

    test('the offer closes the answer and is kept apart for the polisher', () async {
      final reply = await answer(sites, offer: OfferActivity.mine);
      const offer = "Heading out to mine it? Tell me where you are and I'll point you to the closest spots.";
      expect(reply.answer, endsWith(' $offer'));
      expect(reply.followUp, offer);
    });

    test('with a reference place: closest tier first, then the rest of the system', () async {
      final lorville = path([('Lorville', 'landingzone'), hurston, stanton]);
      final reply = await answer(sites, origin: lorville);
      expect(
          reply.answer,
          'Closest to Lorville: Magda near Hurston (~35%). Elsewhere in Stanton: '
          'Lyria near ArcCorp (~35%) and Calliope near MicroTech (~33%).');
    });

    test('nothing near the pilot, but some in their system', () async {
      final tressler = path([('Port Olisar', 'station'), ('Crusader', 'planet'), stanton]);
      final reply = await answer(sites, origin: tressler);
      expect(reply.answer, startsWith('Nothing near Port Olisar. In Stanton: Magda near Hurston (~35%)'));
    });

    test('none in the pilot\'s system: the rest are only "elsewhere", never "closest"',
        () async {
      final levski = path([('Levski', 'station'), ('Nyx', 'system')]);
      final reply = await answer(sites, origin: levski);
      expect(reply.answer,
          'None in Nyx. In Pyro: Adir near Pyro V (~44%) and Bloom (~35%). In Stanton: Magda near Hurston (~35%).');
    });

    test('the pilot named only a system: "In Stanton", never "Nothing near Stanton" '
        '(found live: "I am on stanton" answered "Nothing near Stanton. In Stanton: …")', () async {
      final reply = await answer(sites, origin: path([stanton]));
      expect(reply.answer,
          'In Stanton: Magda near Hurston (~35%), Lyria near ArcCorp (~35%) and Calliope near MicroTech (~33%).');
      expect(reply.answer, isNot(contains('Nothing near')));

      final inNyx = await answer(sites, origin: path([('Nyx', 'system')]));
      expect(inNyx.answer,
          'None in Nyx. In Pyro: Adir near Pyro V (~44%) and Bloom (~35%). In Stanton: Magda near Hurston (~35%).');
    });

    test('the pilot\'s system has fewer spots than an answer names: the best of the other '
        'systems fill the rest (found live: aluminium from Pyro IV named only Terminus Belt, '
        '~15%, and left out Hurston, ~44%)', () async {
      const aluminum = LoreCandidate(ref: EntityRef(kind: EntityKind.commodity, id: 'Aluminum', name: 'Aluminum'));
      final reply = await TemplateLoreSynthesizer(random: Random(1), withOpeners: false).synthesize(
          Answer(LoreContext(
            frame: frame,
            candidates: const [aluminum],
            mineSites: [
              site([('Hurston', 'planet'), stanton], 44.0),
              site([('Magda', 'moon'), hurston, stanton], 34.8),
              site([('Keeger Belt', 'asteroid_belt'), ('Nyx', 'system')], 20.8),
              site([('Terminus Belt', 'ring'), ('Terminus', 'planet'), pyro], 14.9),
            ],
            origin: path([('Pyro IV', 'planet'), pyro]),
          )),
          languageTag: 'en-US');
      expect(
          reply.answer,
          'Nothing near Pyro IV. In Pyro: Terminus Belt near Terminus (~15%). '
          'In Stanton: Hurston (~44%). In Nyx: Keeger Belt (~21%).');
    });

    group('tungsten: three Pyro sites and one in Stanton, all ~29%', () {
      const tungsten = LoreCandidate(ref: EntityRef(kind: EntityKind.commodity, id: 'Tungsten', name: 'Tungsten'));
      const pyroV = ('Pyro V', 'planet');
      final tie = [
        site([('Adir', 'moon'), pyroV, pyro], 28.5),
        site([('Fairo', 'moon'), pyroV, pyro], 28.5),
        site([('Pyro Inner Belt (Type 2)', 'asteroid_cluster'), pyro], 28.5),
        site([('L-Point Field (Type F)', 'lagrange_field'), stanton], 28.5),
      ];
      Future<String> reply({PlacePath? origin, EntityRef? onlyIn, List<MineSite>? at}) async =>
          (await TemplateLoreSynthesizer(random: Random(1), withOpeners: true).synthesize(
                  Answer(LoreContext(
                    frame: QuestionFrame(
                        rawText: 'x',
                        kind: QuestionKind.whereToMine,
                        attributes: const {LoreAttribute.location},
                        onlyIn: onlyIn),
                    candidates: const [tungsten],
                    mineSites: at ?? tie,
                    origin: origin,
                  )),
                  languageTag: 'en-US'))
              .answer;
      const pyroRef = EntityRef(kind: EntityKind.location, id: 'Pyro', name: 'Pyro');

      test('from Nyx, every system that has it is named, however the tie falls (found live: '
          'three Pyro sites filled the answer and Stanton\'s was left out)', () async {
        final withOpeners = await reply(origin: path([('Nyx', 'system')]));
        expect(withOpeners, endsWith('None in Nyx. In Pyro: Adir near Pyro V (~29%) and Fairo near Pyro V (~29%). '
            'In Stanton: L-Point Field (Type F) (~29%).'));
      });

      test('"only in Pyro?" — no, with the sites outside first, and no opener before a no',
          () async {
        expect(
            await reply(onlyIn: pyroRef),
            'No, Tungsten is also mined by ship at L-Point Field (Type F) in Stanton (~29%). '
            'In Pyro: Adir near Pyro V (~29%), Fairo near Pyro V (~29%) and Pyro Inner Belt (Type 2) (~29%).');
      });

      test('"only in Pyro?" — yes when every site is there', () async {
        expect(await reply(onlyIn: pyroRef, at: tie.take(3).toList()),
            'Yes, Tungsten is only mined by ship in Pyro: Adir near Pyro V (~29%), '
            'Fairo near Pyro V (~29%) and Pyro Inner Belt (Type 2) (~29%).');
      });

      test('"only in Nyx?" — no, and none there at all', () async {
        expect(await reply(onlyIn: const EntityRef(kind: EntityKind.location, id: 'Nyx', name: 'Nyx')),
            "No, Tungsten isn't mined by ship in Nyx. It's mined by ship at Adir in Pyro (~29%), "
            'Fairo in Pyro (~29%), L-Point Field (Type F) in Stanton (~29%), plus 1 more.');
      });
    });

    test('ranked by system: each system by its best site, with how many it has', () async {
      final richestFirst = [...sites, site([('Keeger Belt', 'asteroid_belt'), ('Nyx', 'system')], 20.8)]
        ..sort((a, b) => b.relativeYield!.compareTo(a.relativeYield!));
      Future<LoreReply> ranked(RankOrder order) =>
          TemplateLoreSynthesizer(random: Random(1), withOpeners: false).synthesize(
              Answer(LoreContext(
                frame: QuestionFrame(
                  rawText: "What's the best system then?",
                  kind: QuestionKind.describe,
                  attributes: const {LoreAttribute.location},
                  ranking: Ranking(LoreAttribute.location, order,
                      word: order == RankOrder.highest ? 'best' : 'worst', level: PlaceLevel.system),
                ),
                candidates: const [iron],
                // The repository's order: richest first, reversed for "worst".
                mineSites: order == RankOrder.highest ? richestFirst : richestFirst.reversed.toList(),
              )),
              languageTag: 'en-US');

      expect((await ranked(RankOrder.highest)).answer,
          'Best systems to mine Iron: Pyro (up to ~44% at Adir, 2 sites), '
          'Stanton (up to ~35% at Magda, 5 sites) and Nyx (~21% at Keeger Belt).');
      expect((await ranked(RankOrder.lowest)).answer,
          'Lowest-yield systems to mine Iron: Stanton (down to ~10% at Aaron Halo, 5 sites), '
          'Nyx (~21% at Keeger Belt) and Pyro (down to ~35% at Bloom, 2 sites).');
    });

    test('a planet with a site on a moon\'s ring: that ring is the closest', () async {
      final crusader = path([('Crusader', 'planet'), stanton]);
      final withYela = [
        ...sites,
        site([('Yela Belt', 'ring'), ('Yela', 'moon'), ('Crusader', 'planet'), stanton], 20.5),
      ];
      final reply = await answer(withYela, origin: crusader);
      expect(
          reply.answer,
          'Closest to Crusader: Yela Belt near Yela (~21%). Elsewhere in Stanton: '
          'Magda near Hurston (~35%) and Lyria near ArcCorp (~35%).');
    });
  });

  test('terminals near the pilot: tiered, named by their planet, price kept', () async {
    PlacePath path(List<(String, String)> nodes) =>
        PlacePath([for (final (name, kind) in nodes) PlaceNode(id: name, name: name, kind: kind)]);
    const stanton = ('Stanton', 'system');
    final listings = [
      ShopListing(
          shopName: 'Cubby Blast - New Babbage',
          path: path([('New Babbage', 'landingzone'), ('MicroTech', 'planet'), stanton]),
          priceBuy: 36308),
      ShopListing(
          shopName: 'Admin - HUR-L2',
          path: path([('HUR-L2 Faithful Dream Station', 'station'), ('HUR-L2', 'lagrange'), ('Hurston', 'planet'), stanton]),
          priceBuy: 42715),
      ShopListing(shopName: "Teach's", path: path([('Levski', 'station'), ('Nyx', 'system')]), priceBuy: 42715),
    ];
    const frame = QuestionFrame(
        rawText: 'where can I buy it', kind: QuestionKind.howToGet, attributes: {LoreAttribute.price});
    const panther = LoreCandidate(ref: EntityRef(kind: EntityKind.item, id: 'p', name: 'Panther Repeater'));
    final reply = await TemplateLoreSynthesizer(random: Random(1), withOpeners: false).synthesize(
        Answer(LoreContext(
            frame: frame,
            candidates: const [panther],
            listings: listings,
            origin: path([('Lorville', 'landingzone'), ('Hurston', 'planet'), stanton]))),
        languageTag: 'en-US');
    expect(
        reply.answer,
        'Closest to Lorville, you can buy it at HUR-L2 Faithful Dream Station near Hurston (42,715 aUEC). '
        'Elsewhere in Stanton: New Babbage near MicroTech (36,308 aUEC). '
        'In Nyx: Levski (42,715 aUEC).');

    // Best system to sell it: the listings come best price first, one per
    // place; each system shows its best terminal.
    final sell = await TemplateLoreSynthesizer(random: Random(1), withOpeners: false).synthesize(
        Answer(LoreContext(
          frame: const QuestionFrame(
            rawText: 'Which system is best to sell it?',
            kind: QuestionKind.describe,
            attributes: {LoreAttribute.price},
            ranking: Ranking(LoreAttribute.price, RankOrder.highest,
                word: 'best', side: PriceSide.sell, level: PlaceLevel.system),
          ),
          candidates: const [panther],
          listings: [
            ShopListing(shopName: 'A', path: path([('Levski', 'station'), ('Nyx', 'system')]), priceSell: 900),
            ShopListing(
                shopName: 'B',
                path: path([('New Babbage', 'landingzone'), ('MicroTech', 'planet'), stanton]),
                priceSell: 800),
            ShopListing(
                shopName: 'C',
                path: path([('Lorville', 'landingzone'), ('Hurston', 'planet'), stanton]),
                priceSell: 700),
          ],
        )),
        languageTag: 'en-US');
    expect(sell.answer,
        'Best systems to sell Panther Repeater: Nyx (900 aUEC at Levski) and Stanton (800 aUEC at New Babbage).');

    final inStanton = await TemplateLoreSynthesizer(random: Random(1), withOpeners: false).synthesize(
        Answer(LoreContext(
            frame: frame, candidates: const [panther], listings: listings, origin: path([stanton]))),
        languageTag: 'en-US');
    expect(
        inStanton.answer,
        'In Stanton, you can buy it at New Babbage near MicroTech (36,308 aUEC) and '
        'HUR-L2 Faithful Dream Station near Hurston (42,715 aUEC). In Nyx: Levski (42,715 aUEC).');
  });

  test('"where are you?" and a noted location', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    const frame = QuestionFrame(rawText: 'closest place to mine iron', kind: QuestionKind.whereToMine);
    final ask = await synth.synthesize(const AskLocation(LoreContext(frame: frame)), languageTag: 'en-US');
    expect(ask.answer, 'Where are you? Name a planet, moon or station.');
    expect(ask.outcome, LoreOutcome.asked);

    const lorville = EntityRef(kind: EntityKind.location, id: 'starmap_lorville', name: 'Lorville');
    final noted = await synth.synthesize(
        const Noted(
          QuestionFrame(rawText: "I'm at Lorville", kind: QuestionKind.statesLocation),
          lorville,
          PlacePath([
            PlaceNode(id: 'starmap_lorville', name: 'Lorville', kind: 'landingzone'),
            PlaceNode(id: 'strata_hur', name: 'Hurston', kind: 'planet'),
            PlaceNode(id: 'STANTON', name: 'Stanton', kind: 'system'),
          ]),
        ),
        languageTag: 'en-US');
    expect(noted.answer, "Got it, you're at Lorville on Hurston.");
    expect(noted.outcome, LoreOutcome.noted);
  });

  test('placeWithParent: on a surface, near an orbit, in a system', () {
    PlaceNode n(String name, String kind) => PlaceNode(id: name, name: name, kind: kind);
    expect(placeWithParent(PlacePath([n('Lorville', 'landingzone'), n('Hurston', 'planet'), n('Stanton', 'system')])),
        'Lorville on Hurston');
    expect(placeWithParent(PlacePath([n('Everus Harbor', 'station'), n('Hurston', 'planet'), n('Stanton', 'system')])),
        'Everus Harbor near Hurston');
    expect(placeWithParent(PlacePath([n('Hurston', 'planet'), n('Stanton', 'system')])), 'Hurston in Stanton');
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

  test('an article passage is shown without its markdown headings', () async {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    final ctx = LoreContext(
      frame: _frame(),
      passages: const [
        LorePassage(
          chunkId: 2,
          title: 'Siege of Tiber',
          body: '# SIEGE OF TIBER \nThe **Siege** of Tiber was a key battle.\n\n# BACKGROUND\n\nOrion was lost.',
          sourceRef: 'galactapedia:x',
          license: 'cig-text',
          score: 0.9,
          kind: 'prose',
        ),
      ],
    );
    final reply = await synth.synthesize(Answer(ctx), languageTag: 'en-US');
    expect(reply.answer, isNot(contains('#')));
    expect(reply.answer, contains('Siege of Tiber.'));
    expect(reply.answer, contains('Background.'));
    expect(reply.answer, contains('The Siege of Tiber was a key battle.'));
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
                    path: PlacePath.named(['Stanton Gateway', 'Nyx']),
                    priceSell: 10000),
              ]));
      expect(sell, endsWith('Best places to sell Agricium: Stanton Gateway in Nyx (10,000 aUEC).'));

      final mine = await answer(
          const Ranking(LoreAttribute.location, RankOrder.highest, word: 'best'),
          (f) => LoreContext(frame: f, candidates: const [agricium], mineSites: const [
                MineSite(path: PlacePath.named(['Bloom', 'Pyro']), note: '', relativeYield: 35),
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
          path: PlacePath.named(['Levski', 'Delamar', 'Nyx']),
          priceBuy: 1358280),
      ShopListing(
          shopName: 'New Deal - Teasa Spaceport - Lorville',
          path: PlacePath.named(['Lorville', 'Hurston', 'Stanton']),
          priceBuy: 1290370),
      ShopListing(
          shopName: "Teach's Rentals - Levski",
          path: PlacePath.named(['Levski', 'Delamar', 'Nyx']),
          priceRent: 27166),
      ShopListing(
          shopName: 'Traveler Rentals - Area 18',
          path: PlacePath.named(['Area18', 'ArcCorp', 'Stanton']),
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
          'You can rent it at Area18 in Stanton (27,166 aUEC) and Levski in Nyx (27,166 aUEC).');
    });

    test('equal prices: the same place first, whatever order the source lists them in', () async {
      const q = 'How much is the Avenger Titan?';
      expect(await ask(q, PriceSide.buy, at: listings.reversed.toList()), await ask(q, PriceSide.buy));
    });

    test('asked to rent: renting leads', () async {
      expect(await ask('Where can I rent an Avenger Titan?', PriceSide.rent),
          startsWith('You can rent it at Area18 in Stanton (27,166 aUEC)'));
    });

    test('a terminal that only buys from the pilot is a place to sell — the old '
        'line read "You can buy it at … (sells 150,000 aUEC)"', () async {
      const quantainium = LoreCandidate(
          ref: EntityRef(kind: EntityKind.commodity, id: 'Quantanium', name: 'Quantainium'));
      final answer = await ask('How much is Quantainium?', PriceSide.buy, subject: quantainium, at: const [
        ShopListing(shopName: 'Admin - Levski', path: PlacePath.named(['Levski', 'Nyx']), priceSell: 140000),
        ShopListing(shopName: 'Admin - Ruin Station', path: PlacePath.named(['Ruin Station', 'Pyro']), priceSell: 130000),
        ShopListing(shopName: 'Fallow Field', path: PlacePath.named(['Fallow Field', 'Pyro']), priceSell: 170000),
        ShopListing(shopName: 'Canard View', path: PlacePath.named(['Canard View', 'Pyro']), priceSell: 170000),
      ]);
      expect(answer,
          'You can sell it at Canard View in Pyro (170,000 aUEC), Fallow Field in Pyro (170,000 aUEC), '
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

  group('blueprints', () {
    final synth = TemplateLoreSynthesizer(random: Random(1), withOpeners: false);
    const killshot = LoreCandidate(
      ref: EntityRef(kind: EntityKind.blueprint, id: 'bp-kill', name: 'Killshot Rifle'),
      facts: {'type': 'FPS Weapon'},
    );
    const asked = QuestionFrame(
      rawText: 'where do i get the killshot rifle blueprint',
      kind: QuestionKind.describe,
      attributes: {LoreAttribute.blueprint},
    );
    BlueprintDrop drop(String title, double chance, {bool illegal = false}) => BlueprintDrop(
        missionTitle: title, giver: 'Vaughn', illegal: illegal, dropChance: chance, poolSize: 3);
    BlueprintInfo info({
      List<BlueprintDrop> drops = const [],
      bool byDefault = false,
      int? seconds = 150,
      String name = 'Killshot Rifle',
      String? grade,
    }) =>
        BlueprintInfo(
          id: 'bp-$name-$grade',
          name: name,
          outputType: 'FPS Weapon',
          grade: grade,
          craftSeconds: seconds,
          defaultAvailable: byDefault,
          ingredients: const [
            BlueprintIngredient(name: 'Iron', quantityScu: 0.06),
            BlueprintIngredient(name: 'Hadanite', quantity: 7),
          ],
          drops: drops,
        );
    Future<String> say(LoreContext ctx) async =>
        (await synth.synthesize(Answer(ctx), languageTag: 'en-US')).answer;

    test('where it drops, best chance first, and what crafting takes', () async {
      final text = await say(LoreContext(frame: asked, candidates: const [killshot], blueprints: [
        info(drops: [drop('A Challenging Contract', 1, illegal: true), drop('Clear the Outpost', 0.4)]),
      ]));
      expect(
          text,
          'The Killshot Rifle blueprint can drop from 2 missions: A Challenging Contract '
          '(Vaughn, illegal) and Clear the Outpost (Vaughn, 40% chance). Crafting takes '
          '2 minutes 30 seconds and needs 0.06 SCU of Iron and 7 Hadanite.');
    });

    test('one mission is named alone; past five, "plus N more"', () async {
      final one = await say(LoreContext(
          frame: asked, candidates: const [killshot], blueprints: [info(drops: [drop('Solo', 1)])]));
      expect(one, startsWith('The Killshot Rifle blueprint can drop from Solo (Vaughn).'));

      final many = await say(LoreContext(frame: asked, candidates: const [killshot], blueprints: [
        info(drops: [for (var i = 1; i <= 7; i++) drop('Mission $i', 1)]),
      ]));
      expect(many, contains('7 missions: '));
      expect(many, contains('plus 2 more'));
    });

    test('a starting blueprint says so; one with no drops says that', () async {
      expect(
          await say(LoreContext(
              frame: asked, candidates: const [killshot], blueprints: [info(byDefault: true)])),
          startsWith('The Killshot Rifle blueprint is available from the start.'));
      expect(
          await say(LoreContext(frame: asked, candidates: const [killshot], blueprints: [info()])),
          startsWith("The Killshot Rifle blueprint isn't known to drop from any mission."));
    });

    test('two blueprints sharing a name say what each makes', () async {
      final text = await say(LoreContext(frame: asked, candidates: const [killshot], blueprints: [
        info(name: 'Serac', grade: '1'),
        info(name: 'Serac', grade: '2'),
      ]));
      expect(text, contains('The Serac (FPS Weapon, grade 1) blueprint'));
      expect(text, contains('The Serac (FPS Weapon, grade 2) blueprint'));
    });

    test('an item with no blueprint is told so, honestly', () async {
      final reply = await synth.synthesize(
          Answer(LoreContext(
              frame: const QuestionFrame(
                  rawText: 'how do i craft the panther repeater',
                  kind: QuestionKind.describe,
                  attributes: {LoreAttribute.blueprint}),
              candidates: [_item()])),
          languageTag: 'en-US');
      expect(reply.answer, "I don't have a blueprint for the Panther Repeater.");
      expect(reply.hedged, isTrue);
    });

    test('naming none: the counts, and "my" gets an honest first line', () async {
      LoreContext overview(String q) => LoreContext(
            frame: QuestionFrame(rawText: q, kind: QuestionKind.describe,
                attributes: const {LoreAttribute.blueprint}),
            blueprintOverview: const BlueprintOverview(total: 1606, defaultCount: 8),
          );
      expect(
          await say(overview('What are my blueprints?')),
          "I don't know which blueprints you own yet. Tell me as you get them, like "
          '"I got the Killshot Rifle blueprint". There are 1,606 blueprints, 8 of them '
          "available from the start. Name one and I'll tell you where it drops and what it "
          'takes to craft.');
      expect(await say(overview('How many blueprints are there?')),
          startsWith('There are 1,606 blueprints'));
    });
  });

  group('credits', () {
    final synth = TemplateLoreSynthesizer(random: Random(1));
    LorePassage passage(String sourceRef, String license) => LorePassage(
        chunkId: 1, title: 'Vanduul', body: 'The Vanduul are…', sourceRef: sourceRef,
        license: license, score: 0.7, kind: 'prose');
    Future<List<String>> credits(LoreContext ctx) async =>
        (await synth.synthesize(Answer(ctx), languageTag: 'en-US')).sources;
    const who = QuestionFrame(rawText: 'who are the vanduul', kind: QuestionKind.describe);

    test('a quoted Galactapedia article credits the Galactapedia, not a license code', () async {
      expect(await credits(LoreContext(frame: who, passages: [passage('galactapedia:abc', 'cig-text')])),
          ['Galactapedia, © Cloud Imperium Games']);
      expect(await credits(LoreContext(frame: who, passages: [passage('wiki', 'cig-text')])),
          ['In-game text, © Cloud Imperium Games']);
    });

    test('a structured answer credits the game data, and what a place answer used', () async {
      expect(await credits(LoreContext(frame: _frame(), candidates: [_item()])),
          ['Star Citizen game data via api.star-citizen.wiki']);
      const where = QuestionFrame(
          rawText: 'where can i buy the panther repeater',
          kind: QuestionKind.howToGet,
          attributes: {LoreAttribute.price});
      final listed = await credits(LoreContext(
        frame: where,
        candidates: [_item()],
        listings: [
          ShopListing(shopName: 'Dumper\'s Depot', path: PlacePath.named(const ['Area18', 'ArcCorp']),
              priceBuy: 100),
        ],
      ));
      expect(listed, contains(startsWith('Terminal prices: UEX')));
      expect(listed, isNot(contains(startsWith('Strata'))));
    });
  });

  test('item types read as nouns: named where a split would read wrong, split otherwise', () {
    expect(itemTypeNoun('WeaponGun'), 'gun');
    expect(itemTypeNoun('Char_Clothing_Legs'), 'pair of pants');
    expect(itemTypeNoun('Char_Armor_Helmet'), 'helmet');
    expect(itemTypeNoun('QuantumFuelTank'), 'quantum fuel tank');
    expect(itemTypeNoun('PowerPlant'), 'power plant');
    expect(itemTypeNoun('FPS_Consumable'), 'medical item');
    expect(itemTypeNoun('Char_Head_Piercings'), 'head piercings');
  });

  group('comparisons', () {
    LoreCandidate ship(String name, Map<Measure, double> stats) => LoreCandidate(
          ref: EntityRef(kind: EntityKind.ship, id: name, name: name),
          measures: {for (final e in stats.entries) e.key: MeasureValue.number(e.value)},
        );
    Future<String> say(Comparison c, List<LoreCandidate> cs) async {
      final ctx = LoreContext(
          frame: QuestionFrame(rawText: 'x', kind: QuestionKind.describe, comparison: c), candidates: cs);
      return (await TemplateLoreSynthesizer(random: Random(1), withOpeners: false)
              .synthesize(Answer(ctx), languageTag: 'en-US'))
          .answer;
    }

    final gladius = ship('Gladius', {Measure.speedMax: 1193, Measure.mass: 55646});
    final arrow = ship('Arrow', {Measure.speedMax: 1215});

    test('a value one side lacks is said, never compared past', () async {
      expect(await say(const Comparison(attribute: LoreAttribute.mass, word: 'heavier', yesNo: true), [gladius, arrow]),
          "I don't have mass data for the Arrow. The Gladius weighs 55,646 kg.");
    });

    test('"No," when the first one named loses; a tie says so', () async {
      expect(await say(const Comparison(attribute: LoreAttribute.speed, word: 'faster', yesNo: true), [gladius, arrow]),
          'No, the Arrow is faster: 1,215 m/s, against 1,193 m/s for the Gladius.');
      expect(await say(const Comparison(attribute: LoreAttribute.speed), [gladius, gladius]),
          'They have the same speed: 1,193 m/s.');
    });

    test('a named attribute with no comparative: higher or lower', () async {
      expect(await say(const Comparison(attribute: LoreAttribute.speed, order: RankOrder.lowest), [gladius, arrow]),
          'The Gladius has the lower speed: 1,193 m/s, against 1,215 m/s for the Arrow.');
    });

    test('a general comparison comes with a table: the best value per stat lit, a gap a dash', () async {
      final ctx = LoreContext(
          frame: const QuestionFrame(rawText: 'x', kind: QuestionKind.describe, comparison: Comparison()),
          candidates: [
            LoreCandidate(
                ref: const EntityRef(kind: EntityKind.ship, id: 'g', name: 'Gladius'),
                facts: const {'role': 'Light Fighter'},
                measures: {
                  Measure.speedMax: MeasureValue.number(1193),
                  Measure.shieldHp: MeasureValue.number(6336),
                  Measure.mass: MeasureValue.number(55646),
                }),
            LoreCandidate(
                ref: const EntityRef(kind: EntityKind.ship, id: 'a', name: 'Arrow'),
                facts: const {'role': 'Light Fighter'},
                measures: {Measure.speedMax: MeasureValue.number(1215), Measure.mass: MeasureValue.number(35564)}),
          ]);
      final table = (await TemplateLoreSynthesizer(random: Random(1)).synthesize(Answer(ctx), languageTag: 'en-US'))
          .table!;
      expect(table.columns, ['Gladius', 'Arrow']);
      final rows = {for (final r in table.rows) r.label: r};
      expect(rows['Role']!.values, ['light fighter', 'light fighter']);
      expect(rows['Speed']!.values, ['1,193 m/s', '1,215 m/s']);
      expect(rows['Speed']!.best, 1);
      expect(rows['Shield']!.values, ['6,336 HP', null]);
      expect(rows['Shield']!.best, isNull, reason: 'one side has no value');
      expect(rows['Mass']!.best, isNull, reason: 'more mass is not better');
    });

    test('a comparison on one stat is a sentence, no table', () async {
      final ctx = LoreContext(
          frame: const QuestionFrame(
              rawText: 'x', kind: QuestionKind.describe, comparison: Comparison(attribute: LoreAttribute.speed)),
          candidates: [gladius, arrow]);
      expect((await TemplateLoreSynthesizer(random: Random(1)).synthesize(Answer(ctx), languageTag: 'en-US')).table,
          isNull);
    });

    test('no stat both sides have: says so', () async {
      expect(await say(const Comparison(), [ship('A', {}), ship('B', {})]),
          "I don't have stats to compare the A and B on.");
    });
  });
}
