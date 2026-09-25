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

    test('ending in a question mark always counts', () {
      expect(isQuestionShaped('panther repeater?'), isTrue);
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
}
