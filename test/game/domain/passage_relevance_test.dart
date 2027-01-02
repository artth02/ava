import 'package:ava/game/domain/lore/passage_relevance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  bool answers(String title, String question) =>
      passageAnswers(title: title, question: question);

  test('a passage answers a question that names it', () {
    expect(answers('Vanduul', 'Who are the Vanduul?'), isTrue);
    expect(answers('Messer Era', 'Tell me about the Messer Era'), isTrue);
    expect(answers('Code Blue Apparel', 'What is Code Blue Apparel?'), isTrue);
  });

  test('half the title named is enough, as long as that is two of its words', () {
    expect(answers('Battle of Vega II', 'What happened at the battle of Vega?'), isTrue);
    // One shared word of a longer title is a coincidence, not the subject:
    // found live, "who polices the empire?" got the Xi'an Empire article.
    expect(answers("Xi'an Empire (SaoXy'an)", 'who polices the empire?'), isFalse);
    expect(answers('UEE Army', 'What is the UEE?'), isFalse);
  });

  test('a lookalike never does: whole words only', () {
    // Found live: "blueprints" split into "blue" + "print" by the embedding
    // model scored 0.38 against this article.
    expect(answers('Code Blue Apparel', 'What are my blueprints?'), isFalse);
    expect(answers('Idris-M', "what's my ship?"), isFalse);
    expect(answers('Messer Era War Crimes Trials', 'Tell me about the Messer Era'), isFalse);
  });

  test("a title's alias in brackets is not part of its name", () {
    expect(answers("Xi'an Empire (SaoXy'an)", "What is the Xi'an Empire?"), isTrue);
    // The alias alone, when it is all the title has.
    expect(answers('(Kilian IX)', 'What is Kilian?'), isTrue);
    expect(answers("Xi'an Empire (SaoXy'an)", 'who polices the empire?'), isFalse);
  });

  group('a long title is also known by its last word', () {
    bool short(String title, String question,
            [List<String> others = const [], double score = 0.6]) =>
        passageShortName(title: title, question: question, others: others, score: score);

    test('when that word is said and no other article has it', () {
      expect(short('United Empire of Earth Imperator', 'Who is the Imperator?'), isTrue);
      expect(short('United Empire of Earth Imperator', 'Who is the Imperator?', ['Imperator Day']),
          isFalse);
    });

    test('only when the passage is similar enough', () {
      // Found on the real corpus: "What are the trials?" scored 0.42.
      expect(short('Messer Era War Crimes Trials', 'What are the trials?', const [], 0.42), isFalse);
      expect(short('Messer Era War Crimes Trials', 'What are the trials?', const [], 0.5), isTrue);
    });

    test('never for a short title, or a word the question lacks', () {
      expect(short("Xi'an Empire (SaoXy'an)", 'who polices the empire?'), isFalse);
      expect(short('UEE Army', 'What is the army?'), isFalse);
      expect(short('United Empire of Earth Imperator', 'Who is the Emperor?'), isFalse);
    });
  });

  test('a title of only short or filler words answers nothing', () {
    expect(answers('Of the', 'of the'), isFalse);
    expect(answers('', 'anything'), isFalse);
  });

  group(
    'an article named in full over a place that is only part of its title',
    () {
      bool over(String title, String question, List<String> places) =>
          articleNamedOverPlace(
            title: title,
            question: question,
            placeNames: places,
          );

      test('"the Siege of Tiber" is the siege, not the system Tiber', () {
        expect(
          over('Siege of Tiber', 'How did the Siege of Tiber end?', ['Tiber']),
          isTrue,
        );
        expect(
          over('Battle of Vega II', 'What happened at the Battle of Vega II?', [
            'Vega II',
          ]),
          isTrue,
        );
        expect(
          over('Hurston Dynamics', 'Who owns Hurston Dynamics?', ['Hurston']),
          isTrue,
        );
      });

      test('a title that only adds a kind of place stays the place', () {
        expect(
          over('Stanton System', 'Tell me about the Stanton system', [
            'Stanton',
          ]),
          isFalse,
        );
        expect(
          over('Nyx Gateway', 'What is the Nyx gateway?', ['Nyx']),
          isFalse,
        );
      });

      test(
        'needs every word of the title said, and the place inside the title',
        () {
          expect(
            over('Siege of Tiber', 'How did it end in Tiber?', ['Tiber']),
            isFalse,
          );
          expect(
            over('Siege of Tiber', 'How did the Siege of Tiber end?', ['Pyro']),
            isFalse,
          );
          expect(over('Tiber', 'Tell me about Tiber', ['Tiber']), isFalse);
          expect(
            over('Siege of Tiber', 'How did the Siege of Tiber end?', const []),
            isFalse,
          );
        },
      );
    },
  );
}
