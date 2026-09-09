import 'dart:async';
import 'dart:typed_data';

import '../logging/console_log.dart';
import 'microphone_service.dart';
import 'pcm.dart';
import 'speech_transcriber.dart';
import 'voice_activity_detector.dart';

enum VoiceListenerPhase { stopped, listening, hearing, transcribing }

sealed class VoiceEvent {
  const VoiceEvent();
}

class VoicePhaseChanged extends VoiceEvent {
  const VoicePhaseChanged(this.phase);
  final VoiceListenerPhase phase;
}

class VoiceTranscript extends VoiceEvent {
  const VoiceTranscript(this.text);
  final String text;
}

/// Continuous listening loop (spec Layer 1): mic stream → [VoiceActivityDetector]
/// → [SpeechTranscriber] → [VoiceTranscript] events. One utterance is
/// transcribed at a time; audio captured meanwhile is still segmented and
/// queued.
///
/// Every capture transition ([start], [stop], [pauseForPlayback],
/// [resumeAfterPlayback], internal restarts) runs through a single serialized
/// queue ([_serialized]) so two of them can never race the mic handle. Each
/// opened stream carries a generation tag ([_streamGen]); a `done`/`error`
/// callback from a superseded stream is ignored, so an orphaned capture can
/// never trip the restart counter.
class VoiceListener {
  VoiceListener({
    required this.mic,
    required this.transcriber,
    this.log,
    VoiceActivityDetector Function()? vadFactory,
  }) : _vadFactory = vadFactory ?? VoiceActivityDetector.new;

  final MicrophoneService mic;
  final SpeechTranscriber transcriber;
  final ConsoleLog? log;
  final VoiceActivityDetector Function() _vadFactory;

  /// Unexpected mic-stream deaths (route change, macOS engine hiccup) are
  /// retried this many times before the listener gives up and the user must
  /// re-arm continuous listening.
  static const int _maxRestarts = 3;
  static const Duration _restartDelay = Duration(milliseconds: 500);

  final _events = StreamController<VoiceEvent>.broadcast();
  final _levels = StreamController<double>.broadcast();
  StreamSubscription<Uint8List>? _sub;
  VoiceActivityDetector? _vad;
  final _pendingUtterances = <Uint8List>[];
  bool _draining = false;
  bool _running = false;
  bool _muted = false;
  bool _paused = false;
  int _muteGen = 0;
  int _streamGen = 0;
  String? _deviceId;
  double _level = 0;
  int _restarts = 0;
  DateTime _streamStartedAt = DateTime.now();

  /// Serializes every capture transition. Chained, error-swallowing.
  Future<void> _op = Future<void>.value();

  Stream<VoiceEvent> get events => _events.stream;
  bool get isMuted => _muted;

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _op.then((_) => action());
    _op = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Ignore captured audio until [unmute]. Used while A.V.A is speaking so its
  /// own TTS is not transcribed back into a command (feedback loop). Drops any
  /// half-captured or queued utterance and the in-flight transcription. Unlike
  /// [pauseForPlayback] this keeps the mic stream open.
  void mute() {
    if (_muted) return;
    _muted = true;
    _muteGen++;
    _pendingUtterances.clear();
    if (_vad != null) _vad = _vadFactory();
    _pushLevel(0);
    if (_running) _emitPhase(VoiceListenerPhase.listening);
  }

  void unmute() {
    if (!_muted) return;
    _muted = false;
    if (_vad != null) _vad = _vadFactory();
  }

  /// Close the capture stream for the duration of audio playback (spoken
  /// confirmations). On macOS an output opening while `record` captures tears
  /// the capture tap down anyway; doing it deliberately keeps it off the
  /// restart counter and removes the self-hearing path. Pair with
  /// [resumeAfterPlayback].
  Future<void> pauseForPlayback() => _serialized(() async {
        if (!_running || _paused) return;
        _paused = true;
        _muteGen++;
        _pendingUtterances.clear();
        _streamGen++; // orphan the current stream's callbacks
        await _sub?.cancel();
        _sub = null;
        await mic.stopStream();
        _pushLevel(0);
        _emitPhase(VoiceListenerPhase.listening);
      });

  Future<void> resumeAfterPlayback() => _serialized(() async {
        if (!_running || !_paused) return;
        _paused = false;
        _restarts = 0;
        _vad = _vadFactory();
        try {
          await _openCapture();
        } catch (e) {
          log?.error('Mic resume failed: $e');
          _restarts++;
          unawaited(_serialized(_restartCapture));
        }
      });

  /// Per-chunk mic RMS (0..1) while capturing; drops to 0 on [stop]. Drives the
  /// input-level meter. Broadcast, fires ~30–50×/s.
  Stream<double> get levels => _levels.stream;
  double get level => _level;
  bool get isRunning => _running;

  Future<void> start({String? deviceId}) => _serialized(() async {
        if (_running) await _stopImpl();
        _deviceId = deviceId;
        _muted = false;
        _paused = false;
        _restarts = 0;
        _running = true;
        _vad = _vadFactory();
        try {
          await _openCapture();
        } catch (e) {
          _running = false;
          log?.error('Could not open microphone stream: $e');
          rethrow;
        }
        log?.info('Voice trigger: listening');
      });

  /// (Re)opens the `record` stream and wires it up. Caller owns `_running`.
  Future<void> _openCapture() async {
    final gen = ++_streamGen;
    final stream = await mic.startStream(deviceId: _deviceId);
    if (gen != _streamGen || !_running) {
      // A newer transition superseded us while awaiting — drop this stream.
      await mic.stopStream();
      return;
    }
    _streamStartedAt = DateTime.now();
    _sub = stream.listen(
      _onAudio,
      onError: (Object e) => log?.warning('Mic stream error: $e'),
      onDone: () => _onStreamClosed(gen),
    );
    _emitPhase(VoiceListenerPhase.listening);
  }

  /// The mic stream ended. Expected during [stop] / [pauseForPlayback];
  /// otherwise the device dropped out — rebuild the capture a few times before
  /// giving up. Only the *current* stream's `done` is honoured, so an orphaned
  /// capture from an overlapping transition can never trip the counter.
  void _onStreamClosed(int gen) {
    if (gen != _streamGen || !_running || _paused) return;

    if (DateTime.now().difference(_streamStartedAt) >
        const Duration(seconds: 5)) {
      _restarts = 0; // survived a while → a fresh fault, not a flap
    }
    if (_restarts >= _maxRestarts) {
      _giveUp();
      return;
    }
    _restarts++;
    log?.warning('Mic stream ended — restarting capture ($_restarts/'
        '$_maxRestarts)');
    unawaited(_serialized(_restartCapture));
  }

  Future<void> _restartCapture() async {
    if (!_running || _paused) return;
    await _sub?.cancel();
    _sub = null;
    await Future<void>.delayed(_restartDelay);
    if (!_running || _paused) return;
    _vad = _vadFactory();
    try {
      await _openCapture();
    } catch (e) {
      log?.error('Mic restart failed: $e');
      _restarts++;
      if (_restarts >= _maxRestarts) {
        _giveUp();
      } else {
        unawaited(_serialized(_restartCapture));
      }
    }
  }

  void _giveUp() {
    log?.error('Mic capture keeps dropping — turn continuous listening off '
        'and on to retry.');
    unawaited(_serialized(_stopImpl));
  }

  Future<void> stop() => _serialized(_stopImpl);

  Future<void> _stopImpl() async {
    if (!_running) return;
    _running = false;
    _paused = false;
    _streamGen++;
    await _sub?.cancel();
    _sub = null;
    final tail = _vad?.flush();
    _vad = null;
    if (tail != null) _pendingUtterances.add(tail);
    await mic.stopStream();
    _pushLevel(0);
    _emitPhase(VoiceListenerPhase.stopped);
    log?.info('Voice trigger: stopped');
  }

  Future<void> dispose() async {
    await stop();
    await _events.close();
    await _levels.close();
  }

  void _onAudio(Uint8List chunk) {
    if (_muted || _paused) return;
    _pushLevel(pcm16Rms(chunk));
    final vad = _vad;
    if (vad == null) return;
    final wasSpeaking = vad.isSpeaking;
    final utterances = vad.add(chunk);
    if (vad.isSpeaking != wasSpeaking) {
      _emitPhase(vad.isSpeaking
          ? VoiceListenerPhase.hearing
          : VoiceListenerPhase.listening);
    }
    if (utterances.isNotEmpty) {
      _pendingUtterances.addAll(utterances);
      unawaited(_drain());
    }
  }

  Future<void> _drain() async {
    if (_draining) return;
    _draining = true;
    try {
      while (_pendingUtterances.isNotEmpty) {
        final pcm = _pendingUtterances.removeAt(0);
        final gen = _muteGen;
        _emitPhase(VoiceListenerPhase.transcribing);
        String text = '';
        try {
          text = await transcriber.transcribe(pcm);
        } catch (e) {
          // A transcriber must never wedge the pipeline on "transcribing".
          log?.warning('Transcription failed: $e');
        }
        // Muted (or a mute toggled) while this was transcribing → it may be
        // A.V.A's own voice; drop it.
        if (!_muted && !_paused && gen == _muteGen && text.trim().isNotEmpty) {
          _emit(VoiceTranscript(text.trim()));
        }
        _emitPhase(_running && (_vad?.isSpeaking ?? false)
            ? VoiceListenerPhase.hearing
            : (_running
                ? VoiceListenerPhase.listening
                : VoiceListenerPhase.stopped));
      }
    } finally {
      _draining = false;
    }
  }

  void _emit(VoiceEvent e) {
    if (!_events.isClosed) _events.add(e);
  }

  void _pushLevel(double v) {
    _level = v;
    if (!_levels.isClosed) _levels.add(v);
  }

  void _emitPhase(VoiceListenerPhase p) => _emit(VoicePhaseChanged(p));
}
