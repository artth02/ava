import 'dart:convert';
import 'dart:math';

import 'package:ava/core/llm/chat_completion_client.dart';
import 'package:ava/game/data/lore/llm_lore_synthesizer.dart';
import 'package:ava/game/data/lore/template_lore_synthesizer.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:flutter_test/flutter_test.dart';

QuestionFrame _frame() =>
    const QuestionFrame(rawText: 'what is the panther repeater', kind: QuestionKind.describe);

LoreCandidate _item() => const LoreCandidate(
      ref: EntityRef(kind: EntityKind.item, id: 'x', name: 'Panther Repeater'),
      facts: {'type': 'LaserRepeater', 'size': '3'},
    );

String _validJson({List<String> usedFacts = const ['item Panther Repeater']}) => jsonEncode({
      'answer': 'The Panther Repeater is a size 3 laser repeater.',
      'followUpQuestion': null,
      'usedFacts': usedFacts,
    });

void main() {
  final ctx = LoreContext(frame: _frame(), candidates: [_item()]);
  final decision = Answer(ctx);
  final fallback = TemplateLoreSynthesizer(random: Random(1));

  test('a well-formed, grounded reply goes to llm mode', () async {
    final llm = FakeLlm(queue: [
      Success(content: _validJson(), elapsed: Duration.zero),
    ]);
    final synth = LlmLoreSynthesizer(llm: llm, fallback: fallback);

    final reply = await synth.synthesize(decision, languageTag: 'en-US');

    expect(reply.mode, LoreReplyMode.llm);
    expect(reply.outcome, LoreOutcome.answered);
    expect(reply.answer, contains('Panther Repeater'));
    expect(reply.usedFacts, ['item Panther Repeater']);
  });

  test('a transport failure falls back to the template synthesizer', () async {
    final llm = FakeLlm(
        queue: [const Failure(ChatCompletionError.transport, 'connection refused')]);
    final synth = LlmLoreSynthesizer(llm: llm, fallback: fallback);

    final reply = await synth.synthesize(decision, languageTag: 'en-US');

    expect(reply.mode, LoreReplyMode.template);
    expect(reply.outcome, LoreOutcome.answered);
  });

  test('malformed JSON falls back to the template synthesizer', () async {
    final llm = FakeLlm(
        queue: [const Success(content: 'not json at all', elapsed: Duration.zero)]);
    final synth = LlmLoreSynthesizer(llm: llm, fallback: fallback);

    final reply = await synth.synthesize(decision, languageTag: 'en-US');

    expect(reply.mode, LoreReplyMode.template);
  });

  test('an answer over the length cap falls back', () async {
    final tooLong = jsonEncode({
      'answer': 'x' * 421,
      'followUpQuestion': null,
      'usedFacts': <String>[],
    });
    final llm = FakeLlm(queue: [Success(content: tooLong, elapsed: Duration.zero)]);
    final synth = LlmLoreSynthesizer(llm: llm, fallback: fallback);

    final reply = await synth.synthesize(decision, languageTag: 'en-US');

    expect(reply.mode, LoreReplyMode.template);
  });

  test('a usedFacts entry not present in the FACTS block falls back '
      '(groundedness check)', () async {
    final llm = FakeLlm(queue: [
      Success(content: _validJson(usedFacts: const ['the ship carries 12 missiles']),
          elapsed: Duration.zero),
    ]);
    final synth = LlmLoreSynthesizer(llm: llm, fallback: fallback);

    final reply = await synth.synthesize(decision, languageTag: 'en-US');

    expect(reply.mode, LoreReplyMode.template);
  });

  test('a usedFacts entry that is a real substring of a FACTS line is accepted', () async {
    final llm = FakeLlm(queue: [
      Success(content: _validJson(usedFacts: const ['size 3']), elapsed: Duration.zero),
    ]);
    final synth = LlmLoreSynthesizer(llm: llm, fallback: fallback);

    final reply = await synth.synthesize(decision, languageTag: 'en-US');

    expect(reply.mode, LoreReplyMode.llm);
  });

  test('the seed sent to the LLM is the turnSeed', () async {
    final llm = FakeLlm(queue: [Success(content: _validJson(), elapsed: Duration.zero)]);
    final synth = LlmLoreSynthesizer(llm: llm, fallback: fallback);

    await synth.synthesize(decision, languageTag: 'en-US', turnSeed: 99);

    expect(llm.requests.single.seed, 99);
  });
}
