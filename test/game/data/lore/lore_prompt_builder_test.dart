import 'package:ava/game/data/lore/lore_prompt_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const builder = LorePromptBuilder();

  test('the system prompt is byte-identical per language, so cache_prompt hits', () {
    expect(builder.systemPrompt('en-US'), builder.systemPrompt('en-US'));
    expect(builder.systemPrompt('pt-BR'), contains('Portuguese (pt-BR)'));
    expect(builder.systemPrompt('en-US'), isNot(contains('{languageLine}')));
  });

  test('the model gets the question and the draft, and nothing to pick facts from', () {
    final messages = builder.build(
      question: "What's the mass of the Gladius?",
      draft: 'The Gladius weighs 20,000 kg.',
      languageTag: 'en-US',
    );

    expect(messages.map((m) => m.role), ['system', 'user']);
    expect(messages.last.content,
        "QUESTION: What's the mass of the Gladius?\nDRAFT: The Gladius weighs 20,000 kg.");
    expect(messages.last.content, isNot(contains('FACTS')));
  });

  test('the instructions say reword only: keep numbers and names, add nothing', () {
    final system = builder.systemPrompt('en-US');
    expect(system, contains('Keep every number, unit and name exactly'));
    expect(system, contains('Add nothing that is\nnot in DRAFT'));
    expect(system, isNot(contains('—')), reason: 'no em dash, even as an example');
  });
}
