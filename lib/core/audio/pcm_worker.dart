import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

/// A blocking, synchronous job that turns PCM audio into text (a native
/// recogniser behind FFI, say). Built and run inside a [PcmWorker]'s isolate, so
/// it may hold non-sendable native handles.
abstract interface class PcmJob {
  /// Blocks until [pcm16] is transcribed.
  String run(Uint8List pcm16);

  /// Releases native resources; called once when the worker shuts down.
  void dispose();
}

/// Builds the [PcmJob] inside the worker isolate from a sendable [config].
/// Must be a top-level (or static) function so it can cross the isolate
/// boundary. [log] forwards a message to the owner's `onLog`.
typedef PcmJobFactory = FutureOr<PcmJob> Function(
  Object? config,
  void Function(String level, String message) log,
);

/// Runs a [PcmJob] on its own isolate.
///
/// A native decode is a synchronous FFI call: on the UI isolate it freezes every
/// frame (and the mic stream's event handling) for as long as it takes, and
/// building the model there freezes the app for seconds. Here the UI isolate only
/// exchanges messages; audio moves as [TransferableTypedData] (no copy).
///
/// Requests are answered in order, one at a time — the same serial behaviour the
/// in-process recogniser had.
class PcmWorker {
  PcmWorker._(this._isolate, this._commands, this._ports, this._onLog);

  final Isolate _isolate;
  final SendPort _commands;
  final List<ReceivePort> _ports; // replies, errors, exits — closed on dispose
  final void Function(String level, String message)? _onLog;

  final _pending = <int, Completer<String>>{};
  final _exited = Completer<void>(); // the isolate is gone
  int _nextId = 0;
  bool _closed = false;

  /// Starts the isolate and builds the job in it. Throws [StateError] with the
  /// job's own message when it cannot be built (e.g. a corrupt model), so the
  /// caller can degrade instead of hanging on a worker that never came up.
  static Future<PcmWorker> spawn({
    required PcmJobFactory factory,
    Object? config,
    void Function(String level, String message)? onLog,
  }) async {
    final replies = ReceivePort();
    final errors = ReceivePort();
    final exits = ReceivePort();
    final ports = [replies, errors, exits];
    void closePorts() {
      for (final p in ports) {
        p.close();
      }
    }

    // Each port is listened to once, for its whole life; what a message means
    // changes when start-up ends, so the listeners go through these handles.
    final first = Completer<Object?>();
    void Function(Object?) onReply = (m) {
      if (m is _Log) {
        onLog?.call(m.level, m.message);
      } else if (!first.isCompleted) {
        first.complete(m);
      }
    };
    void Function(String) onDeath = (why) {
      if (!first.isCompleted) first.complete(_InitFailed(why));
    };
    replies.listen((m) => onReply(m));
    errors.listen((e) => onDeath('isolate error: $e'));
    exits.listen((_) => onDeath('isolate exited'));

    final Isolate isolate;
    try {
      isolate = await Isolate.spawn<_Boot>(
        _entry,
        _Boot(factory, config, replies.sendPort),
        onError: errors.sendPort,
        onExit: exits.sendPort,
        debugName: 'pcm-worker',
      );
    } catch (e) {
      closePorts();
      throw StateError('Could not start the worker isolate: $e');
    }

    // The first message decides: ready (with the command port) or a failure.
    final result = await first.future;
    if (result is! _Ready) {
      closePorts();
      isolate.kill(priority: Isolate.immediate);
      throw StateError(result is _InitFailed ? result.message : '$result');
    }

    final worker = PcmWorker._(isolate, result.commands, ports, onLog);
    onReply = worker._onMessage;
    onDeath = worker._onDeath;
    return worker;
  }

  /// Transcribes [pcm16] on the worker. Completes with the job's text, or
  /// throws [StateError] if the job threw or the worker is gone.
  Future<String> run(Uint8List pcm16) {
    if (_closed) return Future.error(StateError('worker is closed'));
    final id = _nextId++;
    final done = _pending[id] = Completer<String>();
    _commands.send(_Request(id, TransferableTypedData.fromList([pcm16])));
    return done.future;
  }

  void _onMessage(Object? m) {
    switch (m) {
      case _Log():
        _onLog?.call(m.level, m.message);
      case _Response():
        final done = _pending.remove(m.id);
        if (done == null) return;
        if (m.error != null) {
          done.completeError(StateError(m.error!));
        } else {
          done.complete(m.text ?? '');
        }
    }
  }

  void _onDeath(String why) {
    _failAll(why);
    if (!_exited.isCompleted) _exited.complete();
  }

  void _failAll(String why) {
    _closed = true;
    for (final c in _pending.values) {
      c.completeError(StateError(why));
    }
    _pending.clear();
  }

  /// Stops the worker (the job is disposed inside it) and fails any request
  /// still waiting.
  Future<void> dispose() async {
    _failAll('worker disposed');
    if (!_exited.isCompleted) {
      _commands.send(const _Shutdown());
      // The isolate frees its native handles once any decode in flight ends and
      // then exits by itself; only a stuck one is cut off.
      await _exited.future.timeout(_shutdownGrace, onTimeout: () {});
    }
    _isolate.kill(priority: Isolate.immediate);
    for (final p in _ports) {
      p.close();
    }
  }
}

/// How long [PcmWorker.dispose] waits for the isolate to wind down on its own.
const _shutdownGrace = Duration(seconds: 3);

// --- messages --------------------------------------------------------------

class _Boot {
  const _Boot(this.factory, this.config, this.replyTo);
  final PcmJobFactory factory;
  final Object? config;
  final SendPort replyTo;
}

class _Ready {
  const _Ready(this.commands);
  final SendPort commands;
}

class _InitFailed {
  const _InitFailed(this.message);
  final String message;
}

class _Log {
  const _Log(this.level, this.message);
  final String level;
  final String message;
}

class _Request {
  const _Request(this.id, this.pcm);
  final int id;
  final TransferableTypedData pcm;
}

class _Response {
  const _Response(this.id, {this.text, this.error});
  final int id;
  final String? text;
  final String? error;
}

class _Shutdown {
  const _Shutdown();
}

// --- the isolate -----------------------------------------------------------

Future<void> _entry(_Boot boot) async {
  final reply = boot.replyTo;
  final PcmJob job;
  try {
    job = await boot.factory(boot.config, (l, m) => reply.send(_Log(l, m)));
  } catch (e) {
    reply.send(_InitFailed('$e'));
    return; // no open ports left: the isolate ends
  }

  final commands = ReceivePort();
  reply.send(_Ready(commands.sendPort));

  await for (final m in commands) {
    if (m is _Request) {
      try {
        final pcm = m.pcm.materialize().asUint8List();
        reply.send(_Response(m.id, text: job.run(pcm)));
      } catch (e) {
        reply.send(_Response(m.id, error: '$e'));
      }
    } else if (m is _Shutdown) {
      break;
    }
  }
  commands.close();
  try {
    job.dispose();
  } catch (_) {/* shutting down anyway */}
}
