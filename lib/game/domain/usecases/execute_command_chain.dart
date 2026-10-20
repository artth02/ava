import 'dart:math';

import '../../../core/text/clause_split.dart';
import '../../../core/trace/command_trace.dart';
import '../../../domain/request_frame.dart';
import 'execute_voice_command.dart';

/// What the intent parser reads for one clause: its words without the
/// polite wrapper ("can you turn on the lights, please?" → "turn on the
/// lights"). Anything that isn't read as an action is passed as it is.
String commandWords(String clause) {
  final request = analyzeRequest(clause);
  return request.kind == RequestKind.action && request.core.isNotEmpty ? request.core : clause;
}

/// Outcome of a full linked-command utterance — one [CommandResult] per
/// clause, in the order spoken.
class ChainResult {
  const ChainResult(this.results);

  final List<CommandResult> results;

  Iterable<CommandResult> get executed =>
      results.where((r) => r.outcome == CommandOutcome.executed);

  /// Each executed clause's [CommandResult.spokenReply], joined into one
  /// sentence so the whole chain gets a single spoken confirmation instead
  /// of one speech turn (and one mic pause/resume) per clause. Replies
  /// already end in their own period, so a plain space keeps this readable
  /// ("Clearance requested. Lights toggled.") instead of doubling stops.
  String? get combinedReply {
    final replies =
        executed.map((r) => r.spokenReply).whereType<String>().toList();
    return replies.isEmpty ? null : replies.join(' ');
  }
}

/// Splits an addressed transcript into clauses ([splitClauses]) and runs
/// each through [ExecuteVoiceCommand] in order. A clause that fails to
/// resolve is skipped — the rest of the chain still runs — matching how a
/// human would read out a list of separate requests.
class ExecuteCommandChain {
  ExecuteCommandChain(
    this._command, {
    this.minGap = const Duration(milliseconds: 350),
    this.maxGap = const Duration(milliseconds: 700),
  });

  final ExecuteVoiceCommand _command;
  final Duration minGap;
  final Duration maxGap;
  static final Random _rng = Random();

  Future<ChainResult> call(
    String addressedCommand, {
    TraceRecorder? trace,
  }) async {
    final clauses = splitClauses(withoutAndFrame(addressedCommand));
    final results = <CommandResult>[];
    for (var i = 0; i < clauses.length; i++) {
      if (i > 0) await Future.delayed(_nextGap());
      results.add(await _command.call(commandWords(clauses[i]), trace: trace));
    }
    return ChainResult(results);
  }

  Duration _nextGap() {
    final spanMs = maxGap.inMilliseconds - minGap.inMilliseconds;
    if (spanMs <= 0) return minGap;
    return minGap + Duration(milliseconds: _rng.nextInt(spanMs + 1));
  }
}
