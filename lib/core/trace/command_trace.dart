/// A single voice-command attempt's chronological trace — one entry per
/// pipeline stage (mic, VAD, STT, intent, keybind resolution, injection,
/// spoken reply), for the Logs tab's "Details" diagram.
///
/// Lives in `lib/core` (not `lib/domain`) so both `core`-layer classes
/// ([VoiceListener], the STT layer) and higher layers (`ExecuteVoiceCommand`,
/// `CommandRunner`) can record into one shared trace without a `core` file
/// importing `domain`/`game` — the same reason `ConsoleLog` itself lives
/// here. [TraceStep.detail] is always a plain, already-formatted string for
/// that reason; it never carries a typed domain payload.
library;

enum TraceStepStatus { ok, skipped, disabled, error }

class TraceStep {
  const TraceStep({
    required this.label,
    required this.status,
    this.detail = '',
    this.durationMs,
  });

  /// Friendly stage name, e.g. "Speech-to-text".
  final String label;
  final TraceStepStatus status;

  /// Already-formatted human text — what was heard/resolved, or why the
  /// step was skipped/disabled/failed.
  final String detail;

  /// Milliseconds spent in this step, or null when not measured (skipped,
  /// disabled, or a step whose cost isn't meaningfully a duration — see
  /// [CommandTrace.totalMs]).
  final int? durationMs;
}

class CommandTrace {
  const CommandTrace({
    required this.startedAt,
    required this.steps,
    required this.totalMs,
    required this.outcome,
  });

  final DateTime startedAt;
  final List<TraceStep> steps;

  /// Sum of the measured steps' [TraceStep.durationMs] — the pipeline's own
  /// processing latency, not wall-clock time the user spent speaking.
  final int totalMs;

  /// Short summary shown as the log line, e.g. "Executed: Open doors".
  final String outcome;
}

/// Builds one [CommandTrace] for a single command attempt. Not shared across
/// attempts — a fresh recorder per utterance/typed command.
class TraceRecorder {
  TraceRecorder() : _start = DateTime.now();

  final DateTime _start;
  final _steps = <TraceStep>[];

  /// Times [body], records it as [TraceStepStatus.ok] on success or
  /// [TraceStepStatus.error] if it throws (rethrown after recording).
  Future<T> step<T>(
    String label,
    Future<T> Function() body, {
    String Function(T result)? detail,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final result = await body();
      sw.stop();
      _steps.add(TraceStep(
        label: label,
        status: TraceStepStatus.ok,
        durationMs: sw.elapsedMilliseconds,
        detail: detail?.call(result) ?? '',
      ));
      return result;
    } catch (e) {
      sw.stop();
      _steps.add(TraceStep(
        label: label,
        status: TraceStepStatus.error,
        durationMs: sw.elapsedMilliseconds,
        detail: '$e',
      ));
      rethrow;
    }
  }

  /// [step] for synchronous work — time spent blocking the calling isolate
  /// (on the UI isolate: time the UI can't draw).
  T stepSync<T>(
    String label,
    T Function() body, {
    String Function(T result)? detail,
  }) {
    final sw = Stopwatch()..start();
    try {
      final result = body();
      sw.stop();
      _steps.add(TraceStep(
        label: label,
        status: TraceStepStatus.ok,
        durationMs: sw.elapsedMilliseconds,
        detail: detail?.call(result) ?? '',
      ));
      return result;
    } catch (e) {
      sw.stop();
      _steps.add(TraceStep(
        label: label,
        status: TraceStepStatus.error,
        durationMs: sw.elapsedMilliseconds,
        detail: '$e',
      ));
      rethrow;
    }
  }

  /// What's been recorded so far, in order.
  List<TraceStep> get steps => List.unmodifiable(_steps);

  /// Records a step that didn't run because an earlier gate stopped the
  /// pipeline (e.g. no call word, a prior step failed).
  void skip(String label, String reason) => _steps.add(
      TraceStep(label: label, status: TraceStepStatus.skipped, detail: reason));

  /// Records a step that didn't run because the user turned it off.
  void disabled(String label, String reason) => _steps.add(TraceStep(
      label: label, status: TraceStepStatus.disabled, detail: reason));

  /// Records a step whose outcome/timing was determined by the caller
  /// directly rather than by wrapping a call with [step].
  void add(String label, TraceStepStatus status,
          {String detail = '', int? durationMs}) =>
      _steps.add(TraceStep(
          label: label, status: status, detail: detail, durationMs: durationMs));

  CommandTrace finish(String outcome) => CommandTrace(
        startedAt: _start,
        steps: List.unmodifiable(_steps),
        totalMs: _steps
            .where((s) => s.durationMs != null)
            .fold(0, (sum, s) => sum + s.durationMs!),
        outcome: outcome,
      );
}
