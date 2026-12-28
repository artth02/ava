import 'package:ava/game/domain/lore/exploration.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/question_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isQuestionShaped', () {
    for (final t in [
      "what's the panther repeater",
      'which drake ship has two seats',
      'where do i buy quantainium',
      'is there a bigger version',
      'tell me about the gladius',
      'show me the loadout',
      'does it have shields?',
    ]) {
      test('"$t" is question-shaped', () => expect(isQuestionShaped(t), isTrue));
    }

    for (final t in [
      'gladius, engage landing gear',
      'fire missiles',
      'never mind',
      'hey ava toggle lights',
    ]) {
      test('"$t" is not question-shaped', () => expect(isQuestionShaped(t), isFalse));
    }

    test('a leading filler is skipped', () {
      expect(isQuestionShaped('hey, what size is the panther'), isTrue);
    });

    test('ending in a question mark counts when nothing wraps the words', () {
      expect(isQuestionShaped('panther repeater?'), isTrue);
    });

    test('what is asked for decides, not the "?"', () {
      expect(isQuestionShaped('can you turn on the lights?'), isFalse);
      expect(isQuestionShaped('could you lower the gear please?'), isFalse);
      expect(isQuestionShaped('can you tell me where I can find a multitool'), isTrue);
      expect(isQuestionShaped('do a barrel roll'), isFalse);
      expect(isQuestionShaped('do I have any iron'), isTrue);
    });
  });

  group('slots', () {
    const parser = QuestionParser();

    test('extracts a numeric size', () {
      final frame = parser.parse('what size 3 weapon fits here');
      expect(frame.slots[Facet.size], '3');
    });

    test('extracts a word-number size', () {
      final frame = parser.parse('give me a size three repeater');
      expect(frame.slots[Facet.size], '3');
    });

    test('extracts an "s3" shorthand size', () {
      final frame = parser.parse('does it take an s3 weapon');
      expect(frame.slots[Facet.size], '3');
    });

    test('extracts a grade letter', () {
      final frame = parser.parse('is there a grade a version');
      expect(frame.slots[Facet.grade], 'A');
    });

    test('no slot present is left out', () {
      final frame = parser.parse('what is the panther repeater');
      expect(frame.slots, isEmpty);
    });
  });

  group('unknown and cancel markers', () {
    const parser = QuestionParser();

    test('unknown marker near "size" marks Facet.size unknown', () {
      final frame = parser.parse("i don't know what size it is");
      expect(frame.unknownFacets, contains(Facet.size));
    });

    test('unknown marker near "grade" marks Facet.grade unknown', () {
      final frame = parser.parse('not sure about the grade');
      expect(frame.unknownFacets, contains(Facet.grade));
    });

    test('isCancelWord recognises cancel phrases', () {
      expect(isCancelWord('never mind'), isTrue);
      expect(isCancelWord('cancel that'), isTrue);
      expect(isCancelWord('forget it'), isTrue);
      expect(isCancelWord('stop'), isTrue);
      expect(isCancelWord('what size'), isFalse);
    });

    test('hasUnknownMarker recognises bare markers', () {
      expect(hasUnknownMarker('whatever works'), isTrue);
      expect(hasUnknownMarker('the panther repeater'), isFalse);
    });
  });

  group('attributes (what the question asks about)', () {
    const parser = QuestionParser();
    Set<LoreAttribute> about(String q, {List<EntityHit> hits = const []}) =>
        parser.parse(q, entityHits: hits).askedAbout;
    EntityHit hit(String matched) => EntityHit(
          ref: EntityRef(kind: EntityKind.item, id: matched, name: matched),
          score: 1,
          matchedText: matched,
        );

    test('blueprint questions ask about blueprints; a "craft" that means a ship does not',
        () {
      expect(about('What are my blueprints?'), contains(LoreAttribute.blueprint));
      expect(about('How do I craft the Killshot Rifle?', hits: [hit('killshot rifle')]),
          contains(LoreAttribute.blueprint));
      expect(about('Where do I get the Killshot Rifle blueprint?', hits: [hit('killshot rifle')]),
          contains(LoreAttribute.blueprint));
      expect(about("what's the recipe for it"), contains(LoreAttribute.blueprint));
      expect(about('which craft is fastest?'), isNot(contains(LoreAttribute.blueprint)));
      expect(about('is that craft any good?'), isNot(contains(LoreAttribute.blueprint)));
    });

    test('every real question from live testing maps to its attribute', () {
      expect(about("What's the mass of the Panther Repeater?"), {LoreAttribute.mass});
      expect(about('how heavy is it'), {LoreAttribute.mass});
      expect(about('How far does a size 3 laser repeater reach?'), {LoreAttribute.range});
      expect(about('where iron is located?'), {LoreAttribute.location});
      expect(about('Where to find iron?'), {LoreAttribute.location});
      expect(about("What's iron scanner code?"), {LoreAttribute.scannerSignal});
      expect(about("What's the rarity of the Tarantula GT-220?"), {LoreAttribute.rarity});
      expect(about("What's the Gladius's top speed?"), {LoreAttribute.speed});
    });

    test('"radar"/"signature" means either signature — the answer picks the '
        'one the entity has', () {
      expect(about('iron radar signature'),
          {LoreAttribute.radarSignature, LoreAttribute.scannerSignal});
    });

    test('the longest phrase wins its span: "quantum speed" is not also "speed"',
        () {
      expect(about('what is the quantum speed of the aurora'), {LoreAttribute.quantumSpeed});
    });

    test('component stats keep their own span: "lock range" is not "range", '
        '"damage per shot" is not DPS, "shield regen" is not "shield"', () {
      expect(about("What's the lock range of the Arrester?"), {LoreAttribute.lockRange});
      expect(about("What's the Arrester's lock time?"), {LoreAttribute.lockTime});
      expect(about("What's the damage per shot of the Tarantula?"), {LoreAttribute.alphaDamage});
      expect(about("What's the shield regen of the Arbiter?"), {LoreAttribute.shieldRegen});
      expect(about("What's the power output of the Cirrus?"), {LoreAttribute.powerOutput});
      expect(about("What's the cooling rate of the Avalanche?"), {LoreAttribute.coolingRate});
      expect(about('How long is the spool time of the Beacon?'), {LoreAttribute.spoolTime});
      expect(about('How much ammo does the Gatling hold?'), {LoreAttribute.ammo});
      expect(about("What's the tracking of the Arrester?"), {LoreAttribute.tracking});
    });

    test('ship flight and ops: the longest phrase keeps its span', () {
      expect(about("What's the Gladius's quantum fuel?"), {LoreAttribute.quantumFuel});
      expect(about("What's the Gladius's quantum range?"), {LoreAttribute.quantumRange});
      expect(about('How much fuel does the Gladius hold?'), {LoreAttribute.hydrogenFuel});
      expect(about("What's the Gladius's boost speed?"), {LoreAttribute.boostSpeed});
      expect(about('How agile is the Gladius?'), {LoreAttribute.agility});
      expect(about("What's the Gladius's roll rate?"), {LoreAttribute.agility});
      expect(about("What's the Gladius's insurance claim time?"), {LoreAttribute.insurance});
      expect(about('How much armor does the Gladius have?'), {LoreAttribute.armor});
    });

    test('a stat that is also an entity\'s name is the stat when something else is '
        'named — "Armor" and "Hydrogen Fuel" are commodities', () {
      EntityHit commodity(String name) => EntityHit(
          ref: EntityRef(kind: EntityKind.commodity, id: name, name: name),
          score: 1,
          matchedText: name.toLowerCase());
      final gladius = EntityHit(
          ref: const EntityRef(kind: EntityKind.ship, id: 'AEGS_Gladius', name: 'Gladius'),
          score: 1,
          matchedText: 'gladius');

      final frame = parser.parse("What's the Gladius's hydrogen fuel?",
          entityHits: [commodity('Hydrogen Fuel'), gladius]);
      expect(frame.entityHits.map((h) => h.ref.id), ['AEGS_Gladius']);
      expect(frame.askedAbout, {LoreAttribute.hydrogenFuel});

      // Part of a stat phrase too: a commodity named "Power:" took the
      // "power" of "power generation" (real-corpus sweep).
      final power = parser.parse("What's the Gladius's power generation?", entityHits: [
        const EntityHit(
            ref: EntityRef(kind: EntityKind.commodity, id: 'Electricity', name: 'Power:'),
            score: 1,
            matchedText: 'power'),
        gladius,
      ]);
      expect(power.askedAbout, {LoreAttribute.powerOutput});
      expect(power.entityHits.single.ref.id, 'AEGS_Gladius');

      final alone = parser.parse("What's the price of hydrogen fuel?",
          entityHits: [commodity('Hydrogen Fuel')]);
      expect(alone.entityHits.single.ref.id, 'Hydrogen Fuel', reason: 'nothing else named');
      expect(alone.askedAbout, {LoreAttribute.price});
    });

    test('"damage" and "speed" mean a gun\'s DPS or a missile\'s damage, a '
        'ship\'s or a missile\'s speed — the answer picks what the entity has', () {
      expect(about('How much damage does the Arrester do?'),
          {LoreAttribute.dps, LoreAttribute.missileDamage});
      expect(about('How fast is the Arrester?'), {LoreAttribute.speed, LoreAttribute.missileSpeed});
    });

    test('slot text is not an attribute: "size 3" is a filter, "what size" is a question',
        () {
      expect(about('mass of a size 3 laser repeater'), {LoreAttribute.mass});
      expect(about('what size is the panther'), {LoreAttribute.size});
    });

    test('entity names are not read as attribute words', () {
      expect(about('what is the mass of the arbor mining laser',
              hits: [hit('arbor mining laser')]),
          {LoreAttribute.mass});
    });

    test('a general question asks about nothing specific', () {
      expect(about('tell me about the gladius'), isEmpty);
    });

    test('the question kind adds what its phrasing implies', () {
      expect(about('what components does the shiv have'), contains(LoreAttribute.loadout));
      expect(about('where can i mine quantainium'), contains(LoreAttribute.location));
    });

    test('identifyShip words are search terms, not attributes', () {
      expect(about('which ship has two seats and cargo'), isEmpty);
    });
  });

  group('kind detection', () {
    const parser = QuestionParser();

    test('howToGet', () {
      expect(parser.parse('where do i buy the panther repeater').kind,
          QuestionKind.howToGet);
    });

    test('howToGet: bare "where to find/get" also classifies, not just '
        '"where do/can i ..."', () {
      expect(parser.parse('where to find iron').kind, QuestionKind.howToGet);
      expect(parser.parse('where to get titanium').kind, QuestionKind.howToGet);
      expect(parser.parse('where to buy a repeater').kind, QuestionKind.howToGet);
    });

    test('"find"/"get"/"buy" never surface as unexplained descriptors — they '
        'are the classification verb, not content the answer needs to cover',
        () {
      expect(parser.parse('where to find iron').descriptors, isNot(contains('find')));
      expect(parser.parse('where to get iron').descriptors, isNot(contains('get')));
      expect(parser.parse('where to buy iron').descriptors, isNot(contains('buy')));
    });

    test('whereToMine', () {
      expect(parser.parse('where can i mine quantainium').kind,
          QuestionKind.whereToMine);
    });

    test('loadout', () {
      expect(parser.parse('what does the gladius come equipped with').kind,
          QuestionKind.loadout);
    });

    test('loadout: "components"/"parts" phrasing also classifies as loadout',
        () {
      expect(parser.parse('what components does the shiv have').kind,
          QuestionKind.loadout);
      expect(parser.parse("what parts is the shiv fitted with").kind,
          QuestionKind.loadout);
    });

    test('stats', () {
      expect(parser.parse("what's the dps on the panther").kind,
          QuestionKind.stats);
    });

    test('identifyShip', () {
      expect(parser.parse('which ship has two seats and cargo').kind,
          QuestionKind.identifyShip);
    });

    test('describe falls back for a generic question', () {
      expect(parser.parse('tell me about the gladius').kind,
          QuestionKind.describe);
    });

    test('unknown for a non-question', () {
      expect(parser.parse('engage landing gear').kind, QuestionKind.unknown);
    });
  });

  group('addressed ship', () {
    test('addressedCall seeds addressedShipId', () {
      final frame = const QuestionParser()
          .parse("what's your cargo", addressedCall: 'aegs_gladius');
      expect(frame.addressedShipId, 'aegs_gladius');
    });

    test('no addressedCall leaves it null', () {
      final frame = const QuestionParser().parse("what's the cargo");
      expect(frame.addressedShipId, isNull);
    });
  });

  group('ranking (superlatives)', () {
    Ranking? rank(String q, {List<EntityHit> hits = const []}) =>
        const QuestionParser().parse(q, entityHits: hits).ranking;

    EntityHit hit(EntityKind kind, String id, String name, {String? family}) => EntityHit(
        ref: EntityRef(kind: kind, id: id, name: name),
        family: family,
        score: 1,
        matchedText: name.toLowerCase());

    final iron = hit(EntityKind.commodity, 'Iron', 'Iron');
    final gladius = hit(EntityKind.ship, 'AEGS_Gladius', 'Gladius');
    final laserRepeaters = hit(EntityKind.item, 'WeaponGun:LaserRepeater', 'laser repeater',
        family: 'WeaponGun:LaserRepeater');

    test('a superlative that names its attribute, with the scope words left over', () {
      final r = rank('Which light fighter is the fastest?')!;
      expect(r.attribute, LoreAttribute.speed);
      expect(r.order, RankOrder.highest);
      expect(r.implied, isTrue);
      expect(r.scopeWords, 'light fighter');
    });

    test('a superlative with no stat ranks a kind of thing on its main one', () {
      final r = rank("What's the biggest ship?")!;
      expect(r.attribute, isNull);
      expect(r.byPlace, isFalse);
      expect(r.scopeWords, 'ship');
      expect(rank('What is the best light fighter?')!.scopeWords, 'light fighter');
      // "Mining" describes the ship; nothing names a place.
      expect(rank("What's the best mining ship?")!.scopeWords, 'mining ship');
    });

    test('no stat to take: nothing is ranked', () {
      expect(rank('What is the most popular ship?'), isNull);
      expect(rank("Which ship has the biggest radar signature?"), isNull);
      expect(rank("What's the best way to do this?"), isNull);
    });

    test('a price superlative over a set ranks things, over places places', () {
      final cheapest = rank("What's the cheapest light fighter?")!;
      expect(cheapest.byPlace, isFalse);
      expect(cheapest.side, PriceSide.buy);
      expect(rank("What's the cheapest place to buy iron?", hits: [iron])!.byPlace, isTrue);
      expect(rank("What's the most valuable ore?")!.side, PriceSide.sell);
    });

    test('words that describe what is ranked stay in its scope', () {
      expect(rank("What's the fastest heavy fighter?")!.scopeWords, 'heavy fighter');
      expect(rank("What's the fastest cargo ship?")!.scopeWords, 'cargo ship');
      expect(rank('What is the strongest shield generator?')!.scopeWords, 'shield generator');
    });

    test('a generic superlative takes its attribute from the question', () {
      final frame = const QuestionParser().parse('Which ship has the most cargo?');
      expect(frame.ranking!.attribute, LoreAttribute.cargo);
      expect(frame.ranking!.implied, isFalse);
      expect(frame.ranking!.scopeWords, 'ship');
      // Ranks ships — not a "which ship has …" search, whose words are
      // never read as attributes.
      expect(frame.kind, QuestionKind.describe);
      expect(frame.askedAbout, {LoreAttribute.cargo});
    });

    test('the ranked attribute is always asked about', () {
      final frame = const QuestionParser().parse("What's the heaviest size 3 laser repeater?",
          entityHits: [laserRepeaters]);
      expect(frame.ranking!.attribute, LoreAttribute.mass);
      expect(frame.askedAbout, {LoreAttribute.mass});
    });

    test('places: best place to mine ranks yield; selling for the most ranks the '
        'sell price, highest first', () {
      expect(rank('Best place to mine iron?', hits: [iron])!.attribute, LoreAttribute.location);
      final sell = rank('Where can I sell iron for the most?', hits: [iron])!;
      expect(sell.attribute, LoreAttribute.price);
      expect(sell.side, PriceSide.sell);
      expect(sell.order, RankOrder.highest);
    });

    test('"best" is the pilot\'s view: the best place to buy is the cheapest', () {
      final best = rank('Where is the best place to buy iron?', hits: [iron])!;
      expect(best.side, PriceSide.buy);
      expect(best.order, RankOrder.lowest);
      expect(rank('cheapest place to buy iron', hits: [iron])!.order, RankOrder.lowest);
    });

    test('no ranking without something rankable', () {
      expect(rank("What's the most common ore?"), isNull, reason: 'no attribute');
      expect(rank("What's the Gladius's top speed?", hits: [gladius]), isNull,
          reason: '"top speed" asks for a value');
      expect(rank('Is the Gladius the fastest?', hits: [gladius]), isNull,
          reason: 'one named ship: its value, not a list');
      expect(rank('Which ship has the best radar signature?'), isNull,
          reason: 'a three-part signature has no single sort key');
      expect(rank('Best place to mine?'), isNull, reason: 'no ore to rank the places of');
    });

    test('a family hit is a scope, not "one named item"', () {
      expect(rank('heaviest laser repeater', hits: [laserRepeaters]), isNotNull);
    });

    test('a group hit ("Which Hornet") is a scope too', () {
      final hornets = hit(EntityKind.ship, 'group:ship:hornet', 'Hornet', family: 'group:ship:hornet');
      final r = rank('Which Hornet is the fastest?', hits: [hornets])!;
      expect(r.attribute, LoreAttribute.speed);
    });

    test('renting: the best place to rent is the cheapest', () {
      final cutlass = hit(EntityKind.ship, 'DRAK_Cutlass_Black', 'Cutlass Black');
      final cheapest = rank('Cheapest place to rent a Cutlass Black?', hits: [cutlass])!;
      expect((cheapest.attribute, cheapest.side, cheapest.order),
          (LoreAttribute.price, PriceSide.rent, RankOrder.lowest));
      expect(rank('Best place to rent a Cutlass Black?', hits: [cutlass])!.order, RankOrder.lowest);
    });
  });

  group('priceSide: which terminal price a question is about', () {
    PriceSide? side(String q) => const QuestionParser().parse(q).priceSide;

    test('buy by default, sell or rent when said', () {
      expect(side('How much is the Gladius?'), PriceSide.buy);
      expect(side('Where can I buy a Gladius?'), PriceSide.buy);
      expect(side('Where can I sell Agricium?'), PriceSide.sell);
      expect(side('Where can I rent a Cutlass?'), PriceSide.rent);
      expect(side('What does a Cutlass rental cost?'), PriceSide.rent);
    });

    test('no price asked, no side', () {
      expect(side("What's the mass of the Gladius?"), isNull);
    });

    test('"how much is" asks a price; "how much cargo" does not', () {
      expect(const QuestionParser().parse('How much is the Gladius?').attributes,
          contains(LoreAttribute.price));
      expect(const QuestionParser().parse('How much cargo does the Hull C carry?').attributes,
          isNot(contains(LoreAttribute.price)));
    });
  });

  group('places: near, closest, "I\'m at"', () {
    const parser = QuestionParser();
    const iron = EntityHit(
        ref: EntityRef(kind: EntityKind.commodity, id: 'Iron', name: 'Iron'), score: 1, matchedText: 'iron');
    const hurston = EntityHit(
        ref: EntityRef(kind: EntityKind.location, id: 'strata_hur', name: 'Hurston'),
        score: 1,
        matchedText: 'hurston');
    const lorville = EntityHit(
        ref: EntityRef(kind: EntityKind.location, id: 'starmap_lorville', name: 'Lorville'),
        score: 1,
        matchedText: 'lorville');

    test('a place named next to the subject is where the answer is relative to', () {
      final f = parser.parse('Where can I mine iron near Hurston?', entityHits: const [iron, hurston]);
      expect(f.near, hurston.ref);
      expect(f.entityHits.map((h) => h.ref.id), ['Iron']);
      expect(f.askedAbout, contains(LoreAttribute.location));
    });

    test('a place asked about on its own is the subject, not a reference', () {
      final f = parser.parse('Where is Lorville?', entityHits: const [lorville]);
      expect(f.near, isNull);
      expect(f.entityHits.single.ref, lorville.ref);
    });

    test('"closest", "nearest", "near me" want the nearest place', () {
      for (final q in [
        "Where's the closest place to mine iron?",
        'Nearest spot for iron?',
        'Where can I mine iron near me?',
      ]) {
        expect(parser.parse(q, entityHits: const [iron]).wantsNearest, isTrue, reason: q);
      }
      expect(parser.parse('Where can I mine iron?', entityHits: const [iron]).wantsNearest, isFalse);
    });

    test('"I\'m at Lorville" is a statement of where the pilot is', () {
      for (final q in ["I'm at Lorville", 'we are parked at Lorville', 'currently on Lorville']) {
        final f = parser.parse(q, entityHits: const [lorville]);
        expect(f.kind, QuestionKind.statesLocation, reason: q);
        expect(f.near, lorville.ref, reason: q);
      }
      // A question, or no place named: not a statement.
      expect(parser.parse("I'm at Lorville?", entityHits: const [lorville]).kind,
          isNot(QuestionKind.statesLocation));
      expect(isLocationStatement("I'm at a loss", const []), isFalse);
      expect(opensWithPilotPlace("I'm at Lorville, where can I sell iron?"), isTrue);
    });

    test('gathering verbs ask where it is', () {
      for (final q in ['Where do I collect Pitambu?', 'Where can I gather Pitambu?']) {
        expect(parser.parse(q).kind, QuestionKind.whereToMine, reason: q);
      }
    });
  });

  group('follow-ups: a question that names nothing, about the last subject', () {
    const parser = QuestionParser();
    const aluminum = EntityHit(
        ref: EntityRef(kind: EntityKind.commodity, id: 'Aluminum', name: 'Aluminum'),
        score: 1,
        matchedText: 'aluminium');
    const hurston = EntityHit(
        ref: EntityRef(kind: EntityKind.location, id: 'strata_hur', name: 'Hurston'),
        score: 1,
        matchedText: 'hurston');

    test('reads as a follow-up when every word only frames the question', () {
      for (final q in [
        "What's the best system then?", // found live
        'Which system is best?',
        "What's its mass?",
        'Tell me more about it',
        "What's the rarity?",
      ]) {
        expect(parser.parse(q).followsUp, isTrue, reason: q);
      }
    });

    test('a place pointing back follows up too: "there", "this planet" (found live)', () {
      for (final q in [
        'What do we have there?',
        'What does this planet have?',
        'I mean, what does this planet have?',
        'Is it habitable there?',
      ]) {
        expect(parser.parse(q).followsUp, isTrue, reason: q);
      }
    });

    test('"is there", "are there" and "out there" point at nothing', () {
      for (final q in ['Is there any iron?', 'Are there any mining ships?', 'What is out there?']) {
        expect(parser.parse(q).followsUp, isFalse, reason: q);
      }
    });

    test('not when the question scopes itself, names something, or is a new search', () {
      expect(parser.parse("What's the fastest ship then?").followsUp, isFalse,
          reason: '"ship" scopes the ranking');
      expect(parser.parse('Tell me about the javelin').followsUp, isFalse,
          reason: 'a name that did not resolve is not a reference back');
      expect(parser.parse('Which ship has the most cargo that I can buy?').followsUp, isFalse,
          reason: 'a relative "that" is not a reference back');
      expect(parser.parse('Where can I find aluminium?', entityHits: const [aluminum]).followsUp,
          isFalse);
      expect(parser.parse('which ship has two seats').followsUp, isFalse);
    });

    test('a pronoun standing in for the subject follows up whatever else is said; the place '
        'named becomes the reference, and "only" asks whether it is the only one (found live: '
        '"This means I can only mine it in pyro?" made Pyro the subject)', () {
      const pyro = EntityHit(
          ref: EntityRef(kind: EntityKind.location, id: 'PYRO', name: 'Pyro'), score: 1, matchedText: 'pyro');
      const tungsten = EntityHit(
          ref: EntityRef(kind: EntityKind.commodity, id: 'Tungsten', name: 'Tungsten'),
          score: 1,
          matchedText: 'tungstein');
      const q = 'This means I can only mine it in pyro?';

      expect(parser.parse(q, entityHits: const [pyro]).followsUp, isTrue);
      final carried = parser.parse(q, entityHits: const [pyro], carriedSubject: tungsten);
      expect(carried.entityHits.single.ref, tungsten.ref);
      expect(carried.near, pyro.ref);
      expect(carried.onlyIn, pyro.ref);
      expect(parser.parse('Where can I mine tungsten in Pyro?', entityHits: const [tungsten, pyro]).onlyIn,
          isNull, reason: 'no "only": a plain answer relative to Pyro');
    });

    test('a place alone keeps it a follow-up: the subject is still missing', () {
      final f = parser.parse("What's near Hurston then?", entityHits: const [hurston]);
      expect(f.followsUp, isTrue);
    });

    test('the carried subject is answered about as if said, and marked', () {
      final f = parser.parse("What's the best system then?", carriedSubject: aluminum);
      expect(f.carried, isTrue);
      expect(f.followsUp, isFalse);
      expect(f.entityHits.single.ref, aluminum.ref);
      expect(f.ranking?.attribute, LoreAttribute.location);
      expect(f.ranking?.level, PlaceLevel.system);
      expect(f.ranking?.scopeWords, isEmpty, reason: '"system" and "then" frame, never scope');
    });
  });

  group('rankings by star system', () {
    const parser = QuestionParser();
    const iron = EntityHit(
        ref: EntityRef(kind: EntityKind.commodity, id: 'Iron', name: 'Iron'), score: 1, matchedText: 'iron');
    const agricium = EntityHit(
        ref: EntityRef(kind: EntityKind.commodity, id: 'Agricium', name: 'Agricium'),
        score: 1,
        matchedText: 'agricium');

    test('"best system to mine iron" ranks mine sites by system', () {
      final r = parser.parse("What's the best system to mine iron?", entityHits: const [iron]).ranking!;
      expect((r.attribute, r.order, r.level), (LoreAttribute.location, RankOrder.highest, PlaceLevel.system));
    });

    test('a trading verb ranks terminals by system', () {
      final r = parser.parse('Which system is best to sell Agricium?', entityHits: const [agricium]).ranking!;
      expect((r.attribute, r.side, r.level), (LoreAttribute.price, PriceSide.sell, PlaceLevel.system));
    });

    test('without a system noun a place ranking stays per place', () {
      final r = parser.parse('Best place to mine iron?', entityHits: const [iron]).ranking!;
      expect(r.level, PlaceLevel.site);
    });
  });

  group('list questions', () {
    const parser = QuestionParser();
    EntityHit hit(EntityKind kind, String id, String name, {String? family, String? said}) =>
        EntityHit(
            ref: EntityRef(kind: kind, id: id, name: name),
            family: family,
            score: 1,
            matchedText: said ?? name.toLowerCase());
    final pyro = hit(EntityKind.location, 'PYRO', 'Pyro');
    final gladius = hit(EntityKind.ship, 'AEGS_Gladius', 'Gladius');
    final hornets = hit(EntityKind.ship, 'group:ship:hornet', 'Hornet',
        family: 'group:ship:hornet', said: 'hornets');

    ListRequest? listing(String text, [List<EntityHit> hits = const []]) =>
        parser.parse(text, entityHits: hits).listing;

    test('a list cue and something that names a set', () {
      expect(listing('Can you list me some blueprints?')?.kind, ListKind.blueprint);
      expect(listing('show me grade A coolers')?.kind, ListKind.item);
      expect(listing('which blueprints drop from Vaughn missions?')?.kind, ListKind.blueprint);
      expect(listing('what moons does Hurston have?')?.kind, ListKind.location);
      expect(listing('blueprints that need Hadanite')?.kind, ListKind.blueprint,
          reason: 'noun-led: a phrase that opens on its list noun');
      expect(listing('list the Hornets', [hornets]), isNotNull, reason: 'a group names a set');
      final drake = listing('What ships does Drake make?')!;
      expect((drake.kind, drake.verb), (ListKind.ship, ListVerb.make));
      final mine = listing('what can I mine in Pyro?', [pyro])!;
      expect(mine.verb, ListVerb.mine);
      expect(mine.words, isNot(contains('pyro')), reason: 'a place is a filter, not a word');
      expect(listing('what kinds of ships are there?')!.kinds, isTrue);
      expect(listing('list the light fighters by speed')!.sortKey, 'speedMax');
    });

    test('"list some" with nothing named is still a list request: the answer asks what', () {
      final r = listing('list some')!;
      expect(r.kind, isNull);
    });

    test('rankings, one named thing, where-to questions and commands are not lists', () {
      expect(listing("what's the fastest ship?"), isNull);
      expect(parser.parse("what's the fastest ship?").ranking, isNotNull);
      expect(listing('What components does the Gladius have?', [gladius]), isNull);
      expect(listing('show me the Gladius', [gladius]), isNull);
      expect(listing('where can I mine iron?', [hit(EntityKind.commodity, 'Iron', 'Iron')]), isNull);
      expect(listing('tell me about the Hornet', [hornets]), isNull);
      expect(listing('I bought some ships'), isNull);
    });

    test('a list request is question-shaped; "can you" before a command is not', () {
      expect(isQuestionShaped('list the blueprints'), isTrue);
      expect(isQuestionShaped('can you show me some ships'), isTrue);
      expect(isQuestionShaped('can you lower the landing gear'), isFalse);
      expect(isQuestionShaped('list the landing lights'), isFalse, reason: 'nothing listable named');
    });

    test('game vocabulary counts as naming game data, for speech with no call word', () {
      expect(isListRequest('list some blueprints', const []), isTrue);
      expect(isListRequest('what are you doing tonight', const []), isFalse);
    });
  });
  _conversationTests();
}

void _conversationTests() {
  EntityHit hit(EntityKind kind, String id, String name) =>
      EntityHit(ref: EntityRef(kind: kind, id: id, name: name), score: 1, matchedText: name.toLowerCase());
  final gladius = hit(EntityKind.ship, 'AEGS_Gladius', 'Gladius');
  final arrow = hit(EntityKind.ship, 'ANVL_Arrow', 'Arrow');
  final ranger = hit(EntityKind.item, 'QDRV_Ranger', 'Ranger');
  final nyx = hit(EntityKind.location, 'NYX', 'Nyx');
  QuestionFrame parse(String q, List<EntityHit> hits) => const QuestionParser().parse(q, entityHits: hits);

  group('comparisons', () {
    test('a comparative names the attribute and which end wins; the names keep their order', () {
      final f = parse('Which is faster, the Gladius or the Arrow?', [arrow, gladius]);
      expect(f.comparison?.attribute, LoreAttribute.speed);
      expect(f.comparison?.order, RankOrder.highest);
      expect(f.comparison?.word, 'faster');
      expect(f.entityHits.map((h) => h.ref.name), ['Gladius', 'Arrow']);
      expect(f.ranking, isNull);
      expect(f.listing, isNull);

      expect(parse('which one is lighter, gladius or arrow', [gladius, arrow]).comparison?.order,
          RankOrder.lowest);

      final slow = parse('so, which one is slow then, the gladius or the arrow?', [gladius, arrow]).comparison!;
      expect((slow.attribute, slow.order, slow.word), (LoreAttribute.speed, RankOrder.lowest, 'slower'));
      expect(kComparisonWords, containsAll(['slow', 'faster', 'more']));
    });

    test('"is X faster than Y" is a yes/no about X', () {
      final c = parse('Is the Arrow faster than the Gladius?', [arrow, gladius]).comparison!;
      expect(c.yesNo, isTrue);
      expect(parse('which is faster, the Gladius or the Arrow', [gladius, arrow]).comparison!.yesNo,
          isFalse);
    });

    test('an attribute the question names, or none at all', () {
      expect(parse('which has more shields, the Gladius or the Arrow?', [gladius, arrow]).comparison?.attribute,
          LoreAttribute.shield);
      final general = parse('compare the Gladius and the Arrow', [gladius, arrow]).comparison;
      expect(general, isNotNull);
      expect(general!.attribute, isNull);
    });

    test('not a comparison: one thing, things of two kinds, or nothing comparing them', () {
      expect(parse('is the Gladius fast?', [gladius]).comparison, isNull);
      expect(parse('compare the Gladius and the Ranger', [gladius, ranger]).comparison, isNull);
      expect(parse('I flew the Gladius and the Arrow', [gladius, arrow]).comparison, isNull);
    });
  });

  group('follow-ups', () {
    test('elliptical: a name and only glue', () {
      expect(parse('and the Arrow?', [arrow]).elliptical, isTrue);
      expect(parse('no, I meant the Arrow', [arrow]).elliptical, isTrue);
      expect(parse('what about in Nyx?', [nyx]).elliptical, isTrue);
      expect(parse('tell me about the Arrow', [arrow]).elliptical, isFalse);
      expect(parse("what's the Arrow's speed?", [arrow]).elliptical, isFalse);
      expect(parse('and the fastest?', const []).elliptical, isFalse);
    });

    test('ordinals point at an entry of the last answer', () {
      expect(ordinalReference('tell me about the second one'), 1);
      expect(ordinalReference('how fast is the third one?'), 2);
      expect(ordinalReference('the last one'), -1);
      expect(ordinalReference('number one'), 0);
      expect(ordinalReference('what about the Arrow'), isNull);
      expect(ordinalReference('first person view'), isNull, reason: 'a command');
    });

    test('a comparison cue with no names of its own', () {
      expect(comparisonCue('which one is slower'), isTrue);
      expect(comparisonCue('which has more shields'), isTrue);
      expect(comparisonCue('where can i mine it'), isFalse);
    });
  });
}
