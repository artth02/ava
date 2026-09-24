/// The answer side of a lore turn — what a [LoreAnswerSynthesizer] produces
/// from a [LoreDecision], and the transcript unit [LoreSession] keeps.
library;

import 'lore_session.dart';

enum LoreReplyMode { llm, template }

enum LoreOutcome { answered, asked, taught, notFound, cancelled, expired }

class LoreReply {
  const LoreReply({
    required this.answer,
    this.followUpQuestion,
    this.usedFacts = const [],
    this.sources = const [],
    required this.languageTag,
    required this.mode,
    required this.outcome,
    this.latency = Duration.zero,
    this.understood,
  });

  final String answer;
  final String? followUpQuestion;

  /// What the pipeline took the question to mean (`understandingOf` in
  /// `lore_session.dart`) — shown in the trace dialog so a wrong answer shows
  /// whether parsing, entity resolution or phrasing went wrong.
  final String? understood;

  /// Fact lines the reply actually drew on — the LLM path's groundedness
  /// check verifies each is a substring of a line the FACTS block sent.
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
