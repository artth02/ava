/// The answer side of a lore turn — what a [LoreAnswerSynthesizer] produces
/// from a [LoreDecision], and the transcript unit [LoreSession] keeps.
library;

import 'lore_session.dart';

enum LoreReplyMode {
  /// Worded by the deterministic response builder (`TemplateLoreSynthesizer`).
  template,

  /// The builder's draft, reworded as natural speech by the LLM
  /// ([LoreReply.draft] keeps the original). Truth never changes here, only
  /// wording (`LlmLorePolisher`).
  polished,
}

enum LoreOutcome { answered, asked, taught, notFound, cancelled, expired }

class LoreReply {
  const LoreReply({
    required this.answer,
    this.usedFacts = const [],
    this.sources = const [],
    required this.languageTag,
    required this.mode,
    required this.outcome,
    this.latency = Duration.zero,
    this.understood,
    this.hedged = false,
    this.draft,
  });

  final String answer;

  /// The answer opens with an honest gap ("I don't have mass data for …")
  /// rather than the asked fact — never polished, its wording matters more
  /// than its style.
  final bool hedged;

  /// For a [LoreReplyMode.polished] reply, the builder's draft it was
  /// reworded from — shown under the answer in the trace, so any drift in
  /// wording is visible side by side.
  final String? draft;

  /// What the pipeline took the question to mean (`understandingOf` in
  /// `lore_session.dart`) — shown in the trace dialog so a wrong answer shows
  /// whether parsing, entity resolution or phrasing went wrong.
  final String? understood;

  /// Fact values the reply drew on, as the builder used them.
  final List<String> usedFacts;

  /// Attribution lines ("game data 4.10.0", "starcitizen.tools, CC BY-SA 4.0").
  final List<String> sources;

  final String languageTag;
  final LoreReplyMode mode;
  final LoreOutcome outcome;
  final Duration latency;
}

/// One question/answer pair, kept by [LoreSession] for follow-ups and by the
/// Lore tab transcript.
class LoreTurn {
  const LoreTurn({required this.question, required this.reply, required this.at});

  final String question;
  final LoreReply reply;
  final DateTime at;
}

abstract interface class LoreAnswerSynthesizer {
  Future<LoreReply> synthesize(
    LoreDecision decision, {
    required String languageTag,
    int? turnSeed,
    List<LoreTurn> history = const [],
  });
}
