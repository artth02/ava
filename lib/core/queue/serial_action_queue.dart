import 'dart:async';
import 'dart:collection';
import 'dart:math';

import '../logging/console_log.dart';

/// One unit of work in the FIFO pipeline (ADR-05).
class _Job {
  _Job(this.label, this.task) : completer = Completer<void>();
  final String label;
  final Future<void> Function() task;
  final Completer<void> completer;
}

/// Strict First-In-First-Out execution queue for OS input actions.
///
/// Only one job runs at a time; a humanised [_gap] is inserted *between* jobs
/// so bursts of commands do not machine-gun the game's input handler. The
/// per-keydown latch (100ms) is applied by the injector, not here.
class SerialActionQueue {
  SerialActionQueue({
    this.log,
    Duration minGap = const Duration(milliseconds: 55),
    Duration maxGap = const Duration(milliseconds: 130),
    Random? random,
  })  : _minGapMs = minGap.inMilliseconds,
        _maxGapMs = maxGap.inMilliseconds,
        _rng = random ?? Random() {
    assert(_maxGapMs >= _minGapMs, 'maxGap must be >= minGap');
  }

  final ConsoleLog? log;
  final int _minGapMs;
  final int _maxGapMs;
  final Random _rng;

  final Queue<_Job> _jobs = Queue<_Job>();
  bool _draining = false;
  bool _closed = false;

  int get pending => _jobs.length;

  /// Keys are being pressed right now, or about to be.
  bool get isBusy => _draining;

  /// Adds [task] to the tail. The returned future completes (or errors) when
  /// that specific job has run.
  Future<void> enqueue(String label, Future<void> Function() task) {
    if (_closed) {
      return Future<void>.error(StateError('SerialActionQueue is closed'));
    }
    final job = _Job(label, task);
    _jobs.addLast(job);
    log?.info('QUEUE +"$label"  (depth ${_jobs.length})');
    unawaited(_drain());
    return job.completer.future;
  }

  Future<void> _drain() async {
    if (_draining) return;
    _draining = true;
    try {
      while (_jobs.isNotEmpty) {
        final job = _jobs.removeFirst();
        try {
          await job.task();
          job.completer.complete();
        } catch (e, st) {
          log?.error('QUEUE "${job.label}" failed: $e');
          job.completer.completeError(e, st);
        }
        if (_jobs.isNotEmpty) {
          await Future<void>.delayed(Duration(milliseconds: _nextGapMs()));
        }
      }
    } finally {
      _draining = false;
    }
  }

  int _nextGapMs() =>
      _minGapMs + _rng.nextInt((_maxGapMs - _minGapMs) + 1);

  /// Rejects further work and drops anything still queued.
  void close() {
    _closed = true;
    while (_jobs.isNotEmpty) {
      _jobs.removeFirst().completer.completeError(
            StateError('SerialActionQueue closed before job ran'),
          );
    }
  }
}
