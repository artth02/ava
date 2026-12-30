/// What the pilot asked and what came back, kept on this machine (when they
/// turn it on) so real misses can be found and turned into corpus cases. Pure:
/// the file store is `lib/game/data/lore/file_lore_turn_log.dart`.
///
/// Nothing leaves the machine. A record holds the question as typed or heard,
/// never the pilot's profile.
library;

import 'dart:convert';

import 'lore_reply.dart';

/// The pilot's one-tap verdict on a reply.
enum TurnVerdict { notRight }

/// One lore turn.
class LoreTurnRecord {
  LoreTurnRecord({
    required this.at,
    required this.question,
    required this.answer,
    required this.outcome,
    required this.mode,
    this.understood,
    this.usedFacts = const [],
    this.sources = const [],
    this.latencyMs = 0,
    this.verdict,
  }) {
    if (question.trim().isEmpty) throw ArgumentError.value(question, 'question', 'must not be empty');
  }

  factory LoreTurnRecord.of(String question, LoreReply reply, {required DateTime at}) =>
      LoreTurnRecord(
        at: at,
        question: question,
        answer: reply.answer,
        outcome: reply.outcome,
        mode: reply.mode,
        understood: reply.understood,
        usedFacts: reply.usedFacts,
        sources: reply.sources,
        latencyMs: reply.latency.inMilliseconds,
      );

  factory LoreTurnRecord.fromJson(Map<String, dynamic> j) => LoreTurnRecord(
        at: DateTime.fromMicrosecondsSinceEpoch(_int(j, 'at'), isUtc: true),
        question: _str(j, 'question'),
        answer: _str(j, 'answer'),
        outcome: _named(LoreOutcome.values, _str(j, 'outcome')),
        mode: _named(LoreReplyMode.values, _str(j, 'mode')),
        understood: j['understood'] as String?,
        usedFacts: [for (final f in (j['usedFacts'] as List? ?? const [])) f as String],
        sources: [for (final s in (j['sources'] as List? ?? const [])) s as String],
        latencyMs: (j['latencyMs'] as int?) ?? 0,
        verdict: j['verdict'] == null ? null : _named(TurnVerdict.values, j['verdict'] as String),
      );

  /// [name] among [values]; one this version does not know is a [FormatException]
  /// (a log written by a newer A.V.A), never a guess.
  static T _named<T extends Enum>(List<T> values, String name) => values
      .where((v) => v.name == name)
      .firstOrNull ?? (throw FormatException('unknown value "$name" in the turn log'));

  /// The turn's key: when it was answered, to the microsecond.
  final DateTime at;
  int get id => at.microsecondsSinceEpoch;

  final String question;
  final String answer;
  final LoreOutcome outcome;
  final LoreReplyMode mode;
  final String? understood;
  final List<String> usedFacts;
  final List<String> sources;
  final int latencyMs;
  final TurnVerdict? verdict;

  LoreTurnRecord withVerdict(TurnVerdict v) => LoreTurnRecord(
        at: at,
        question: question,
        answer: answer,
        outcome: outcome,
        mode: mode,
        understood: understood,
        usedFacts: usedFacts,
        sources: sources,
        latencyMs: latencyMs,
        verdict: v,
      );

  /// A turn worth a look: nothing found, or the pilot said it was not right.
  bool get isMiss => outcome == LoreOutcome.notFound || verdict == TurnVerdict.notRight;

  Map<String, dynamic> toJson() => {
        'at': id,
        'question': question,
        'answer': answer,
        'outcome': outcome.name,
        'mode': mode.name,
        if (understood != null) 'understood': understood,
        if (usedFacts.isNotEmpty) 'usedFacts': usedFacts,
        if (sources.isNotEmpty) 'sources': sources,
        'latencyMs': latencyMs,
        if (verdict != null) 'verdict': verdict!.name,
      };

  static int _int(Map<String, dynamic> j, String key) =>
      j[key] as int? ?? (throw FormatException('turn log entry has no "$key"'));
  static String _str(Map<String, dynamic> j, String key) =>
      j[key] as String? ?? (throw FormatException('turn log entry has no "$key"'));
}

/// Where turns are kept.
abstract interface class LoreTurnLog {
  Future<void> record(LoreTurnRecord turn);

  /// Marks the turn answered at [id] ([LoreTurnRecord.id]). A turn the log no
  /// longer holds is ignored: it may have been trimmed.
  Future<void> rate(int id, TurnVerdict verdict);

  /// Every kept turn, oldest first, verdicts applied.
  Future<List<LoreTurnRecord>> read();
}

/// A log in memory, for tests and for when the pilot has not turned the log on.
class MemoryLoreTurnLog implements LoreTurnLog {
  final List<LoreTurnRecord> _turns = [];

  @override
  Future<void> record(LoreTurnRecord turn) async => _turns.add(turn);

  @override
  Future<void> rate(int id, TurnVerdict verdict) async {
    final i = _turns.indexWhere((t) => t.id == id);
    if (i >= 0) _turns[i] = _turns[i].withVerdict(verdict);
  }

  @override
  Future<List<LoreTurnRecord>> read() async => List.unmodifiable(_turns);
}

/// What the kept turns say, for the report.
class TurnSummary {
  TurnSummary(Iterable<LoreTurnRecord> turns) : turns = List.unmodifiable(turns);

  final List<LoreTurnRecord> turns;

  int get total => turns.length;
  int count(LoreOutcome o) => turns.where((t) => t.outcome == o).length;
  List<LoreTurnRecord> get misses => [for (final t in turns) if (t.isMiss) t];

  /// Questions asked more than once (same words, ignoring case and spacing),
  /// most often first: the ones worth fixing first.
  List<({String question, int times})> get repeated {
    final counts = <String, ({String question, int times})>{};
    for (final t in turns.where((t) => t.isMiss)) {
      final key = _same(t.question);
      final seen = counts[key];
      counts[key] = (question: seen?.question ?? t.question, times: (seen?.times ?? 0) + 1);
    }
    return counts.values.where((c) => c.times > 1).toList()
      ..sort((a, b) => b.times.compareTo(a.times));
  }

  /// Corpus entries for the misses, one per distinct question, flagged as gaps
  /// so they report without failing until the pipeline is fixed
  /// (`test/fixtures/lore_question_corpus.json`).
  List<Map<String, dynamic>> corpusStubs() {
    final seen = <String>{};
    return [
      for (final t in misses)
        if (seen.add(_same(t.question))) {'ask': t.question, 'gap': true},
    ];
  }

  /// The question's words alone: case and spacing do not make it another one.
  static String _same(String question) =>
      question.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  String toMarkdown() {
    final b = StringBuffer()
      ..writeln('# Lore turns')
      ..writeln()
      ..writeln('$total turns: ${count(LoreOutcome.answered)} answered, '
          '${count(LoreOutcome.notFound)} not found, ${count(LoreOutcome.asked)} asked back, '
          '${turns.where((t) => t.verdict == TurnVerdict.notRight).length} marked not right.')
      ..writeln();
    if (repeated.isNotEmpty) {
      b.writeln('## Missed more than once');
      for (final r in repeated) {
        b.writeln('- ${r.times}x ${r.question}');
      }
      b.writeln();
    }
    b.writeln('## Misses');
    if (misses.isEmpty) b.writeln('None.');
    for (final t in misses) {
      b
        ..writeln('- **${t.question}** (${t.outcome.name}${t.verdict == null ? '' : ', marked not right'})')
        ..writeln('  - understood: ${t.understood ?? 'n/a'}')
        ..writeln('  - answer: ${t.answer}');
    }
    b
      ..writeln()
      ..writeln('## Corpus stubs')
      ..writeln('```json')
      ..writeln(const JsonEncoder.withIndent('  ').convert(corpusStubs()))
      ..writeln('```');
    return b.toString();
  }
}
