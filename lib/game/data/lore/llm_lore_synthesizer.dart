/// The LLM answer path (`docs/lore-rag-plan.md` §6) — asks `llama-server`
/// for a schema-constrained reply, falls back to [fallback] (the template
/// synthesizer) on any transport/HTTP/schema failure, or when the model's
/// `usedFacts` claims something the FACTS block never actually sent.
library;

import 'dart:convert';

import '../../../core/llm/chat_completion_client.dart';
import '../../../core/logging/console_log.dart';
import '../../domain/lore/lore_reply.dart';
import '../../domain/lore/lore_session.dart';
import 'lore_prompt_builder.dart';

const _kResponseSchema = JsonSchemaFormat(
  name: 'lore_reply',
  schema: {
    'type': 'object',
    'properties': {
      'answer': {'type': 'string', 'minLength': 1, 'maxLength': 420},
      'followUpQuestion': {'type': ['string', 'null'], 'maxLength': 160},
      'usedFacts': {
        'type': 'array',
        'items': {'type': 'string'},
        'maxItems': 6,
      },
    },
    'required': ['answer', 'followUpQuestion', 'usedFacts'],
    'additionalProperties': false,
  },
);

class _ParsedReply {
  const _ParsedReply({required this.answer, this.followUpQuestion, required this.usedFacts});
  final String answer;
  final String? followUpQuestion;
  final List<String> usedFacts;
}

class LlmLoreSynthesizer implements LoreAnswerSynthesizer {
  LlmLoreSynthesizer({
    required this.llm,
    required this.fallback,
    this.prompt = const LorePromptBuilder(),
    this.log,
  });

  final Llm llm;
  final LoreAnswerSynthesizer fallback;
  final LorePromptBuilder prompt;
  final ConsoleLog? log;

  @override
  Future<LoreReply> synthesize(
    LoreDecision decision, {
    required String languageTag,
    int? turnSeed,
    List<LoreTurn> history = const [],
  }) async {
    final sw = Stopwatch()..start();
    final messages = prompt.build(decision, languageTag: languageTag, history: history);
    final result = await llm.complete(ChatCompletionRequest(
      messages: messages,
      responseFormat: _kResponseSchema,
      seed: turnSeed,
    ));

    switch (result) {
      case Success(:final content):
        final parsed = _parseAndVerify(content, prompt.factLines(decision));
        if (parsed == null) {
          log?.warning('Lore LLM reply failed schema/groundedness · using template');
          return fallback.synthesize(decision,
              languageTag: languageTag, turnSeed: turnSeed, history: history);
        }
        sw.stop();
        return LoreReply(
          answer: parsed.answer,
          followUpQuestion: parsed.followUpQuestion,
          usedFacts: parsed.usedFacts,
          sources: _sources(decision),
          languageTag: languageTag,
          mode: LoreReplyMode.llm,
          outcome: _outcomeFor(decision),
          latency: sw.elapsed,
          understood: understandingOf(decision),
        );
      case Failure(:final error, :final detail):
        log?.warning('Lore LLM call failed ($error): $detail · using template');
        return fallback.synthesize(decision,
            languageTag: languageTag, turnSeed: turnSeed, history: history);
    }
  }

  /// Parses the schema-constrained JSON and verifies every `usedFacts` entry
  /// is a substring of a line the FACTS block actually sent — grammar-
  /// constrained decoding guarantees valid JSON *shape*, never truth; a
  /// smaller model is more likely to invent something that merely looks
  /// grounded. Returns null on any violation, which triggers the template
  /// fallback above.
  _ParsedReply? _parseAndVerify(String content, List<String> factLines) {
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(content) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }

    final answer = json['answer'];
    if (answer is! String || answer.isEmpty || answer.length > 420) return null;

    final followUpRaw = json['followUpQuestion'];
    if (followUpRaw != null && (followUpRaw is! String || followUpRaw.length > 160)) {
      return null;
    }
    final followUp = followUpRaw as String?;

    final usedFactsRaw = json['usedFacts'];
    if (usedFactsRaw is! List || usedFactsRaw.length > 6) return null;
    final usedFacts = <String>[];
    for (final f in usedFactsRaw) {
      if (f is! String) return null;
      usedFacts.add(f);
    }

    final lowerLines = factLines.map((l) => l.toLowerCase()).toList();
    for (final fact in usedFacts) {
      final needle = fact.toLowerCase();
      if (!lowerLines.any((l) => l.contains(needle))) return null;
    }

    return _ParsedReply(answer: answer, followUpQuestion: followUp, usedFacts: usedFacts);
  }

  LoreOutcome _outcomeFor(LoreDecision d) => switch (d) {
        Answer() => LoreOutcome.answered,
        Ask() => LoreOutcome.asked,
        Teach() => LoreOutcome.taught,
        NotFound() => LoreOutcome.notFound,
      };

  List<String> _sources(LoreDecision d) {
    final ctx = switch (d) {
      Answer(:final context) => context,
      Ask(:final context) => context,
      Teach(:final context) => context,
      NotFound() => null,
    };
    if (ctx == null) return const [];
    final licenses = ctx.passages.map((p) => p.license).toSet();
    return licenses.isEmpty ? const ['game-data'] : licenses.toList();
  }
}
