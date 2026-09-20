import 'dart:async';
import 'dart:io' show Platform;
import 'dart:isolate';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'kokoro_speakers.dart';
import 'kokoro_synth.dart';

/// Runs the Kokoro model (sherpa-onnx, FFI) on its own isolate.
///
/// Loading the model and every synthesis are long, blocking native calls; on the
/// UI isolate they would freeze every frame. Here the UI isolate only exchanges
/// messages, and the samples come back as [TransferableTypedData] (no copy).
/// Requests are answered one at a time, in order.
class SherpaKokoroSynth implements KokoroSynth {
  SherpaKokoroSynth._(this._isolate, this._commands, this._ports);

  final Isolate _isolate;
  final SendPort _commands;
  final List<ReceivePort> _ports;

  final _pending = <int, Completer<SynthAudio>>{};
  final _exited = Completer<void>();
  int _nextId = 0;
  bool _closed = false;

  /// Starts the isolate and loads the model in it. Throws [StateError] with the
  /// reason when it cannot (missing/corrupt files, a pack with the wrong number
  /// of voices), so the caller can degrade instead of waiting on a dead worker.
  static Future<SherpaKokoroSynth> spawn(
    KokoroModelFiles files,
    KokoroAccent accent, {
    int? threads,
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

    final first = Completer<Object?>();
    void Function(Object?) onReply = (m) {
      if (!first.isCompleted) first.complete(m);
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
        _Boot(files, accent, threads ?? kokoroThreads(), replies.sendPort),
        onError: errors.sendPort,
        onExit: exits.sendPort,
        debugName: 'kokoro-worker',
      );
    } catch (e) {
      closePorts();
      throw StateError('Could not start the Kokoro worker: $e');
    }

    final result = await first.future;
    if (result is! _Ready) {
      closePorts();
      isolate.kill(priority: Isolate.immediate);
      throw StateError(result is _InitFailed ? result.message : '$result');
    }

    final synth = SherpaKokoroSynth._(isolate, result.commands, ports);
    onReply = synth._onMessage;
    onDeath = synth._onDeath;
    return synth;
  }

  @override
  Future<SynthAudio> synthesize(
    String text, {
    required int sid,
    required double speed,
  }) {
    if (_closed) return Future.error(StateError('Kokoro worker is closed'));
    final id = _nextId++;
    final done = _pending[id] = Completer<SynthAudio>();
    _commands.send(_Synth(id, text, sid, speed));
    return done.future;
  }

  void _onMessage(Object? m) {
    switch (m) {
      case _Audio():
        _pending.remove(m.id)?.complete(SynthAudio(
            m.samples.materialize().asFloat32List(), m.sampleRate));
      case _Failed():
        _pending.remove(m.id)?.completeError(StateError(m.message));
      default:
        break;
    }
  }

  void _onDeath(String why) {
    _fail(why);
    if (!_exited.isCompleted) _exited.complete();
  }

  void _fail(String why) {
    _closed = true;
    for (final c in _pending.values) {
      c.completeError(StateError(why));
    }
    _pending.clear();
  }

  @override
  Future<void> dispose() async {
    _fail('Kokoro worker disposed');
    if (!_exited.isCompleted) {
      _commands.send(const _Shutdown());
      await _exited.future.timeout(const Duration(seconds: 3), onTimeout: () {});
    }
    _isolate.kill(priority: Isolate.immediate);
    for (final p in _ports) {
      p.close();
    }
  }
}

// --- messages ---------------------------------------------------------------

class _Boot {
  const _Boot(this.files, this.accent, this.threads, this.replyTo);
  final KokoroModelFiles files;
  final KokoroAccent accent;
  final int threads;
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

class _Synth {
  const _Synth(this.id, this.text, this.sid, this.speed);
  final int id;
  final String text;
  final int sid;
  final double speed;
}

class _Audio {
  const _Audio(this.id, this.samples, this.sampleRate);
  final int id;
  final TransferableTypedData samples;
  final int sampleRate;
}

class _Failed {
  const _Failed(this.id, this.message);
  final int id;
  final String message;
}

class _Shutdown {
  const _Shutdown();
}

// --- the isolate -------------------------------------------------------------

Future<void> _entry(_Boot boot) async {
  final reply = boot.replyTo;
  final sherpa.OfflineTts tts;
  try {
    sherpa.initBindings(); // per isolate: each loads the native library itself
    final f = boot.files;
    tts = sherpa.OfflineTts(sherpa.OfflineTtsConfig(
      model: sherpa.OfflineTtsModelConfig(
        kokoro: sherpa.OfflineTtsKokoroModelConfig(
          model: f.model,
          voices: f.voices,
          tokens: f.tokens,
          dataDir: f.dataDir,
          lexicon: f.lexiconFor(boot.accent),
        ),
        numThreads: boot.threads,
        debug: false,
      ),
    ));
    if (tts.numSpeakers != kKokoroSpeakerCount) {
      final n = tts.numSpeakers;
      tts.free();
      throw StateError('this Kokoro pack has $n voices, A.V.A expects '
          '$kKokoroSpeakerCount (kokoro-multi-lang-v1_0)');
    }
  } catch (e) {
    reply.send(_InitFailed('$e'));
    return; // no open ports left: the isolate ends
  }

  final commands = ReceivePort();
  reply.send(_Ready(commands.sendPort));

  await for (final m in commands) {
    if (m is _Synth) {
      try {
        final audio = tts.generate(text: m.text, sid: m.sid, speed: m.speed);
        reply.send(_Audio(
          m.id,
          TransferableTypedData.fromList([audio.samples]),
          audio.sampleRate,
        ));
      } catch (e) {
        reply.send(_Failed(m.id, '$e'));
      }
    } else if (m is _Shutdown) {
      break;
    }
  }
  commands.close();
  try {
    tts.free();
  } catch (_) {/* shutting down anyway */}
}

/// Intra-op threads for synthesis. Unlike short speech-recognition decodes,
/// synthesis scales with threads: measured with `tool/kokoro_probe.dart` on a
/// 24-core CPU, a two-second reply took ~2.3 s on 2 threads, ~0.65 s on 4 and
/// ~0.52 s on 8 — so 4 gets nearly all of it without a big burst next to the game.
int kokoroThreads() => Platform.numberOfProcessors.clamp(1, 4);
