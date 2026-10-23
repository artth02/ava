/// The answer side of a lore turn — what a [LoreAnswerSynthesizer] produces
/// from a [LoreDecision], and the transcript unit [LoreSession] keeps.
library;

import '../../../core/trace/command_trace.dart';
import 'lore_session.dart';

enum LoreReplyMode {
  /// Worded by the deterministic response builder (`TemplateLoreSynthesizer`).
  template,

  /// The builder's draft, reworded as natural speech by the LLM
  /// ([LoreReply.draft] keeps the original). Truth never changes here, only
  /// wording (`LlmLorePolisher`).
  polished,
}

enum LoreOutcome { answered, asked, taught, notFound, cancelled, expired, noted }

/// A comparison as a grid: one column per thing compared ([columns], in the
/// order said), one row per stat.
class LoreTable {
  LoreTable({required this.columns, required this.rows}) {
    if (columns.length < 2) throw ArgumentError.value(columns, 'columns', 'compares two or more');
    for (final r in rows) {
      if (r.values.length != columns.length) {
        throw ArgumentError.value(r.label, 'rows', 'one value per column');
      }
    }
  }

  final List<String> columns;
  final List<LoreTableRow> rows;
}

class LoreTableRow {
  const LoreTableRow({required this.label, required this.values, this.best});

  /// The stat ("Speed", "Shield").
  final String label;

  /// Per column, as printed ("1,193 m/s"); null where the data has none.
  final List<String?> values;

  /// The column that does best on this stat, for a stat where more is
  /// better; null when none does (a tie, a missing value, mass, a maker).
  final int? best;
}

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
    this.followUp,
    this.stages = const [],
    this.table,
  });

  final String answer;

  /// Where the turn's time went, in order (resolve names, understand,
  /// retrieve…, decide, draft, polish) — the trace dialog's "Time by stage".
  /// A synchronous stage is time the UI isolate was blocked.
  final List<TraceStep> stages;

  /// This reply with [before] recorded ahead of its own [stages] and
  /// [latency] set to the whole turn.
  LoreReply withTurnStages(List<TraceStep> before, Duration turn) => copyWith(
        stages: [...before, ...stages],
        latency: turn,
      );

  /// This reply with [step] recorded after its own [stages].
  LoreReply withStage(TraceStep step) => copyWith(stages: [...stages, step]);

  LoreReply copyWith({List<TraceStep>? stages, Duration? latency, String? answer}) => LoreReply(
        answer: answer ?? this.answer,
        usedFacts: usedFacts,
        sources: sources,
        languageTag: languageTag,
        mode: mode,
        outcome: outcome,
        latency: latency ?? this.latency,
        understood: understood,
        hedged: hedged,
        draft: draft,
        followUp: followUp,
        stages: stages ?? this.stages,
        table: table,
      );

  /// Things set side by side ("compare the Gladius and the Hull C"), for
  /// the chat to draw as a table under [answer]; [answer] stays the spoken
  /// summary. Null for any other reply.
  final LoreTable? table;

  /// The closing offer ("Tell me where you are and I'll…"), already the
  /// last sentence of [answer] — kept apart so polishing rewords only what
  /// comes before it and the offer's wording never drifts.
  final String? followUp;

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

  /// Credits for what the reply used ("Galactapedia, © Cloud Imperium
  /// Games", "Star Citizen game data via api.star-citizen.wiki").
  final List<String> sources;

  final String languageTag;
  final LoreReplyMode mode;
  final LoreOutcome outcome;

  /// The whole turn once [AskLore] has run it; a synthesizer alone reports
  /// its own share.
  final Duration latency;
}

/// One log line for a turn's cost: "1020 ms: resolve names 42 · candidates 3
/// · embed question 18 · polish 790". Stages under a millisecond are left
/// out, skipped ones too.
String stageSummary(LoreReply reply) {
  final timed = [
    for (final s in reply.stages)
      if (s.status != TraceStepStatus.skipped && (s.durationMs ?? 0) > 0)
        '${s.label.toLowerCase()} ${s.durationMs}',
  ];
  return '${reply.latency.inMilliseconds} ms${timed.isEmpty ? '' : ': ${timed.join(' · ')}'}';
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
