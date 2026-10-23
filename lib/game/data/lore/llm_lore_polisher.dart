/// Stage 6 of the lore pipeline, "humanize": the response builder
/// ([builder], a `TemplateLoreSynthesizer` without openers) writes a correct,
/// concise draft; the LLM rewords it as natural speech for this question.
/// **Truth is decided before this point — the LLM only changes wording.**
///
/// Never polished: anything but an answer (asks, teaches, not-founds), a
/// hedged answer ("I don't have mass data for …") and an answer ordered
/// around the pilot's place ("Closest to … Elsewhere in …") — their exact
/// wording matters more than style. A polished reply is only kept if it
/// passes every guard ([polishRejection]); otherwise, and on any transport or
/// HTTP failure, the draft itself is the reply.
library;

import 'dart:convert';

import '../../../core/llm/chat_completion_client.dart';
import '../../../core/logging/console_log.dart';
import '../../../core/trace/command_trace.dart';
import '../../domain/lore/lore_reply.dart';
import '../../domain/lore/lore_session.dart';
import 'lore_prompt_builder.dart';

/// A number as written in any of the reply languages ("1,193", "1.193",
/// "1 193", "545.6", "545,6") — a separator only counts as grouping when
/// three digits follow it, so a list ("2, 3") stays two numbers.
final _number = RegExp(r'\d+(?:[.,   ]\d{3})*(?:[.,]\d+)?');

/// Every number in [text], separators stripped ("1,193" and "1193" match).
List<String> numbersIn(String text) => [
      for (final m in _number.allMatches(text)) m.group(0)!.replaceAll(RegExp(r'\D'), ''),
    ];

/// Capitalized words a reply may open a sentence with without having been in
/// the draft — everything else capitalized must be a name the draft or the
/// question already used.
const _sentenceWords = {
  'the', 'it', "it's", 'its', 'that', "that's", 'this', 'they', 'there', "there's", 'you',
  'your', 'yes', 'no', 'a', 'an', 'at', 'with', 'and', 'but', 'then', 'next', 'right', 'sure',
  'here', "here's", 'those', 'these', 'of', 'in', 'on', 'for', 'from', 'by', 'to', 'as', 'if',
  'so', 'we', 'i', "i'd", 'both', 'each', 'all', 'only', 'after', 'behind', 'followed',
  'ahead', 'top', 'best', 'fastest', 'heaviest', 'most', 'one', 'two', 'three',
};

final _capitalized = RegExp(r"\b[A-Z][\w'’&-]*");
final _wordChars = RegExp(r"[\w'’&-]+");

/// Why [polished] can't replace [draft], or null when it can:
/// - empty, or contains an em dash (never in A.V.A's replies);
/// - rambling: over 1.5x the draft (1.8x for a non-English reply language,
///   where the same words take more letters) — room to turn a terse list
///   into a spoken sentence, not to add material;
/// - a number the draft doesn't have (invented, or misread);
/// - a number from the draft's first sentence missing — that sentence is
///   the asked fact, the one thing the reply must keep. Digits inside one of
///   [names] (the entities the draft is about) are part of a name, not a
///   value: "CF-337 Panther Repeater" said as "the Panther Repeater" drops
///   no value;
/// - a name the draft and [question] never used (an invented maker, ship
///   or place — the draft already holds every name the answer needs).
String? polishRejection(String draft, String polished,
    {required String languageTag, String question = '', List<String> names = const []}) {
  final text = polished.trim();
  if (text.isEmpty) return 'empty';
  if (text.contains('—')) return 'em dash';
  final english = languageTag.toLowerCase().startsWith('en');
  final maxLength = (draft.length * (english ? 1.5 : 1.8)).ceil();
  if (text.length > maxLength) return 'rambling (${text.length} > $maxLength chars)';

  final draftNumbers = numbersIn(draft).toSet();
  final polishedNumbers = numbersIn(text).toSet();
  final invented = polishedNumbers.difference(draftNumbers);
  if (invented.isNotEmpty) return 'numbers not in the draft: ${invented.join(', ')}';
  // Counted, not just present: "A (200 kg), B (200 kg) and C (200 kg)"
  // polished to "A weighs 200 kg" would hide a three-way tie.
  var lead = draft.split(RegExp(r'(?<=[.!?])\s')).first;
  for (final name in names) {
    lead = lead.replaceAll(name, ' ');
  }
  final left = [...numbersIn(text)];
  final dropped = [
    for (final n in numbersIn(lead))
      if (!left.remove(n)) n,
  ];
  if (dropped.isNotEmpty) return 'dropped the asked value: ${dropped.join(', ')}';
  final asked = question.trim().replaceFirst(RegExp(r'[?.!]+$'), '').toLowerCase();
  if (asked.length > 8 && text.toLowerCase().contains(asked)) return 'repeats the question';

  if (english) {
    final known = {
      for (final m in _wordChars.allMatches('$draft $question')) m.group(0)!.toLowerCase(),
    };
    final names = {
      for (final m in _capitalized.allMatches(text))
        if (!known.contains(m.group(0)!.toLowerCase()) &&
            !_sentenceWords.contains(m.group(0)!.toLowerCase()))
          m.group(0)!,
    };
    if (names.isNotEmpty) return 'names not in the draft: ${names.join(', ')}';
  }
  return null;
}

class LlmLorePolisher implements LoreAnswerSynthesizer {
  LlmLorePolisher({
    required this.llm,
    required this.builder,
    this.prompt = const LorePromptBuilder(),
    this.log,
  });

  final Llm llm;

  /// Writes the draft — the reply whenever polishing is skipped or rejected.
  final LoreAnswerSynthesizer builder;
  final LorePromptBuilder prompt;
  final ConsoleLog? log;

  @override
  Future<LoreReply> synthesize(
    LoreDecision decision, {
    required String languageTag,
    int? turnSeed,
    List<LoreTurn> history = const [],
  }) async {
    final draft = await builder.synthesize(decision,
        languageTag: languageTag, turnSeed: turnSeed, history: history);
    if (decision is! Answer || draft.outcome != LoreOutcome.answered) {
      return draft.withStage(polishSkipped('fixed wording'));
    }
    if (draft.hedged) return draft.withStage(polishSkipped('hedged answer'));
    // "Closest to Crusader: … Elsewhere in Stanton: …" — the tiers are the
    // meaning, and a small model flattens them (found live: "The iron is
    // near Stanton, where Lyria is at ~35%").
    if (decision.context.origin != null) {
      return draft.withStage(polishSkipped('ordered around a place'));
    }
    // A list's counts, order and paging are the answer.
    if (decision.context.list != null) return draft.withStage(polishSkipped('a list'));

    // The closing offer is fixed wording — only what comes before it is
    // reworded, and it's appended back unchanged.
    final followUp = draft.followUp;
    final body = followUp != null && draft.answer.endsWith(followUp)
        ? draft.answer.substring(0, draft.answer.length - followUp.length).trim()
        : draft.answer;
    String withFollowUp(String text) => followUp == null ? text : '$text $followUp';

    final sw = Stopwatch()..start();
    final result = await llm.complete(ChatCompletionRequest(
      messages: prompt.build(
          question: decision.context.frame.rawText, draft: body, languageTag: languageTag),
      seed: turnSeed,
      // Rewording, not creating — keep it close to the draft.
      temperature: 0.3,
    ));

    sw.stop();
    // Recorded whatever became of the result: a rejected polish cost the
    // same CPU as a kept one.
    TraceStep polishStep(TraceStepStatus status, String detail) =>
        TraceStep(label: 'Polish', status: status, durationMs: sw.elapsedMilliseconds, detail: detail);

    switch (result) {
      case Success(:final content, :final timings):
        final llmDetail = timings?.describe() ?? 'no server timings';
        final question = decision.context.frame.rawText.trim();
        var polished = cleanPolish(content);
        // A small model sometimes echoes the question before answering it.
        if (question.isNotEmpty && polished.toLowerCase().startsWith(question.toLowerCase())) {
          polished = polished.substring(question.length).trim();
        }
        final rejection = polishRejection(body, polished,
            languageTag: languageTag,
            question: decision.context.frame.rawText,
            names: [for (final c in decision.context.candidates) c.ref.name]);
        if (rejection != null) {
          log?.warning('Lore polish rejected ($rejection) · replying with the draft');
          return draft.withStage(polishStep(TraceStepStatus.error, 'rejected: $rejection · $llmDetail'));
        }
        return LoreReply(
          answer: withFollowUp(polished),
          usedFacts: draft.usedFacts,
          sources: draft.sources,
          languageTag: languageTag,
          mode: LoreReplyMode.polished,
          outcome: draft.outcome,
          latency: draft.latency + sw.elapsed,
          understood: draft.understood,
          draft: draft.answer,
          followUp: followUp,
          stages: [...draft.stages, polishStep(TraceStepStatus.ok, llmDetail)],
          table: draft.table,
        );
      case Failure(:final error, :final detail):
        log?.warning('Lore polish call failed ($error): $detail · replying with the draft');
        return draft.withStage(polishStep(TraceStepStatus.error, '${error.name}: $detail'));
    }
  }
}

/// A "Polish" trace stage that didn't run, and why.
TraceStep polishSkipped(String reason) =>
    TraceStep(label: 'Polish', status: TraceStepStatus.skipped, detail: reason);

/// The model's plain-text reply as a single clean line: a stray
/// `<think>…</think>` block, a leading "REPLY:" label (the prompt's example
/// uses one), wrapping quotes and line breaks are removed. A small model
/// sometimes answers in JSON anyway — `{"answer": "…"}` is unwrapped.
String cleanPolish(String content) {
  var text = content.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '').trim();
  if (text.startsWith('{')) {
    try {
      final answer = (jsonDecode(text) as Map<String, dynamic>)['answer'];
      if (answer is String) text = answer;
    } catch (_) {
      // Not JSON after all — the guards judge it as text.
    }
  }
  text = text
      .replaceFirst(RegExp(r'^(?:reply|answer)\s*:\s*', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  const quotes = {'"': '"', '“': '”', "'": "'"};
  final close = quotes[text.isEmpty ? '' : text[0]];
  if (close != null && text.length > 1 && text.endsWith(close)) {
    text = text.substring(1, text.length - 1).trim();
  }
  return text;
}
