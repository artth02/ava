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

  test('a title of only short or filler words answers nothing', () {
    expect(answers('Of the', 'of the'), isFalse);
    expect(answers('', 'anything'), isFalse);
  });
}
