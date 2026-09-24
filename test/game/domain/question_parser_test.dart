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
}
