import 'dart:async';
import 'dart:typed_data';

import '../logging/console_log.dart';
import '../trace/command_trace.dart';
import 'barge_in_gate.dart';
import 'clip_recorder.dart';
import 'hold_capture.dart';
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
  const VoiceTranscript(this.text, this.trace, {this.held = false});
  final String text;

  /// Said while the talk key was held: meant for A.V.A, call word or not.
  final bool held;

  /// Mic/VAD/STT steps already recorded — the command pipeline continues
  /// recording into this same trace.
  final TraceRecorder trace;
}

/// The pilot talked over A.V.A's reply ([VoiceListener.guardPlayback]): stop
/// the speaker. Capture is already back to normal listening, and what the pilot
/// is saying arrives as a [VoiceTranscript] like any other utterance.
class VoiceBargeIn extends VoiceEvent {
  const VoiceBargeIn({required this.echoPeak, required this.threshold});

  /// The loudest A.V.A reached the mic, and the gate the pilot cleared.
  final double echoPeak;
  final double threshold;
}

/// The talk key went down ([VoiceListener.holdStarted]): a reply being spoken
/// makes way for the pilot.
class VoiceHoldStarted extends VoiceEvent {
  const VoiceHoldStarted();
}

/// One captured utterance awaiting transcription, tagged with the wall-clock
/// time it was segmented so a stale backlog can be dropped instead of
/// transcribed.
typedef _Segment = ({Uint8List pcm, DateTime at, bool held});

/// Continuous listening loop (spec Layer 1): mic stream → [VoiceActivityDetector]
/// → [SpeechTranscriber] → [VoiceTranscript] events. One utterance is
/// transcribed at a time; audio captured meanwhile is still segmented and
/// queued.
///
/// With [holdToTalk] the detector is out of it: an utterance is what was said
/// between [holdStarted] and [holdEnded], and everything else the open mic
/// hears is thrown away ([HoldCapture]).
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
    this.clips,
    this.holdToTalk = false,
    VoiceActivityDetector Function()? vadFactory,
    Duration maxSegmentAge = const Duration(milliseconds: 3500),
    int maxPendingDepth = 6,
    BargeInGate Function(double floorGate)? gateFactory,
  })  : _vadFactory = vadFactory ?? VoiceActivityDetector.new,
        _gateFactory =
            gateFactory ?? ((floor) => BargeInGate(floorGate: floor)),
        _maxSegmentAge = maxSegmentAge,
        _maxPendingDepth = maxPendingDepth;

  final MicrophoneService mic;
  final SpeechTranscriber transcriber;
  final ConsoleLog? log;

  /// Saves each utterance and what was heard for the bench
  /// (`AVA_SAVE_CLIPS`); null in normal use.
  final ClipRecorder? clips;

  /// Push to talk: hear only what is said while the talk key is held.
  final bool holdToTalk;
  final _hold = HoldCapture();
  Timer? _holdTail;
  bool _replyPlaying = false;

  /// The key often comes up with the last sound still on its way.
  static const kHoldTail = Duration(milliseconds: 200);
  final VoiceActivityDetector Function() _vadFactory;
  final BargeInGate Function(double floorGate) _gateFactory;

  /// A queued utterance older than this when [_drain] reaches it is dropped
  /// unheard — by then the pilot has moved on, and transcribing it only makes a
  /// fresher command wait. Keeps a noisy room from backing up the pipeline.
  final Duration _maxSegmentAge;

  /// Hard cap on the pending-transcription queue; on overflow the oldest is
  /// dropped. A genuine command burst is one or two utterances, never six.
  final int _maxPendingDepth;

  /// Unexpected mic-stream deaths (route change, macOS engine hiccup) are
  /// retried this many times before the listener gives up and the user must
  /// re-arm continuous listening.
  static const int _maxRestarts = 3;
  static const Duration _restartDelay = Duration(milliseconds: 500);

  final _events = StreamController<VoiceEvent>.broadcast();
  final _levels = StreamController<double>.broadcast();
  StreamSubscription<Uint8List>? _sub;
  VoiceActivityDetector? _vad;
  final _pending = <_Segment>[];
  bool _draining = false;
  bool _running = false;
  bool _muted = false;
  bool _paused = false;

  /// Non-null while A.V.A speaks with capture kept open ([guardPlayback]):
  /// audio goes to it instead of the VAD.
  BargeInGate? _gate;
  int _muteGen = 0;
  int _fireGen = 0;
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

  bool get isHeld => _hold.isHeld;

  /// The talk key went down. Pressed again before the last hold's tail is
  /// over, it goes on with the same utterance.
  void holdStarted() {
    if (!holdToTalk || !_running || _paused) return;
    final tail = _holdTail;
    if (tail != null) {
      tail.cancel();
      _holdTail = null;
      return;
    }
    if (_hold.isHeld) return;
    // The moment before the press is A.V.A's own voice while it speaks.
    _hold.press(keepPreRoll: !_replyPlaying);
    _emit(const VoiceHoldStarted());
    _emitPhase(VoiceListenerPhase.hearing);
  }

  /// The talk key came up: what was said is transcribed after [kHoldTail].
  void holdEnded() {
    if (!_hold.isHeld || _holdTail != null) return;
    _holdTail = Timer(kHoldTail, () {
      _holdTail = null;
      final pcm = _hold.release();
      _pushLevel(0);
      if (pcm == null) {
        log?.info('Voice: the talk key was held, nothing was said');
        _emitPhase(VoiceListenerPhase.listening);
        return;
      }
      _pending.add((pcm: pcm, at: DateTime.now(), held: true));
      _trimPending();
      unawaited(_drain());
    });
  }

  void _clearHold() {
    _holdTail?.cancel();
    _holdTail = null;
    _hold.clear();
  }

  /// A reply is being spoken with the mic left open ([holdToTalk]).
  void replyPlaying(bool on) => _replyPlaying = on;

  /// Ignore captured audio until [unmute]. Used while A.V.A is speaking so its
  /// own TTS is not transcribed back into a command (feedback loop). Drops any
  /// half-captured or queued utterance and the in-flight transcription. Unlike
  /// [pauseForPlayback] this keeps the mic stream open.
  void mute() {
    if (_muted) return;
    _muted = true;
    _muteGen++;
    _pending.clear();
    if (_vad != null) _vad = _vadFactory();
    _pushLevel(0);
    if (_running) _emitPhase(VoiceListenerPhase.listening);
  }

  /// A real command fired downstream — drop every other utterance still queued
  /// or in flight so A.V.A doesn't go on to run several seconds of stale
  /// chatter as further commands. The in-flight `transcribe()` can't be
  /// cancelled (sync FFI / HTTP), but bumping [_fireGen] makes [_drain] discard
  /// its result.
  void discardPending({String reason = 'command fired'}) {
    _fireGen++;
    if (_pending.isNotEmpty) {
      log?.info('Voice: cleared ${_pending.length} queued utterance(s) '
          '— $reason');
    }
    _pending.clear();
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
        _fireGen++;
        _pending.clear();
        _streamGen++; // orphan the current stream's callbacks
        await _sub?.cancel();
        _sub = null;
        await mic.stopStream();
        _pushLevel(0);
        _emitPhase(VoiceListenerPhase.listening);
      });

  /// The barge-in alternative to [pauseForPlayback]: capture stays open while
  /// A.V.A speaks, but nothing it hears is transcribed. Audio feeds a
  /// [BargeInGate] instead; when the pilot talks over the reply the listener
  /// emits [VoiceBargeIn], goes straight back to normal listening, and hands
  /// the start of what the pilot said to the VAD so the utterance is whole.
  ///
  /// Like [pauseForPlayback] it drops anything queued or in flight. False when
  /// there is no capture to keep open (not running, or paused): the caller
  /// then plays the reply the old way. Call [playbackStarted] when the
  /// speaker's output starts and [endGuard] once the reply and its tail are
  /// over (a no-op after a barge-in).
  Future<bool> guardPlayback() => _serialized(() async {
        if (!_running || _paused || _sub == null) return false;
        _muteGen++;
        _fireGen++;
        _pending.clear();
        final vad = _vad;
        // Drop any half-heard utterance; the room's floor estimate stays.
        vad?.flush();
        _gate = lastGate = _gateFactory(
            vad?.openThreshold ?? VoiceActivityDetector.kDefaultStartThreshold);
        _emitPhase(VoiceListenerPhase.listening);
        return true;
      });

  /// The guarded reply is now audible: the gate starts measuring the echo.
  void playbackStarted() => _gate?.playbackStarted();

  bool get isGuardingPlayback => _gate != null;

  /// The latest reply's gate, kept after it ends so a bench can read what it
  /// measured (`tool/bench/barge_in_probe.dart`).
  BargeInGate? lastGate;

  /// The guarded reply ended without a barge-in: back to normal listening.
  Future<void> endGuard() => _serialized(() async {
        if (_gate == null) return;
        _gate = null;
        _vad?.flush(); // nothing was fed it meanwhile; start it clean anyway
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
        _gate = null;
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
        log?.info(holdToTalk
            ? 'Voice trigger: waiting for the talk key'
            : 'Voice trigger: listening');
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
    log?.error('Mic capture keeps dropping — turn listening off and on to '
        'retry.');
    unawaited(_serialized(_stopImpl));
  }

  Future<void> stop() => _serialized(_stopImpl);

  Future<void> _stopImpl() async {
    if (!_running) return;
    _running = false;
    _paused = false;
    _gate = null;
    _clearHold();
    _streamGen++;
    await _sub?.cancel();
    _sub = null;
    final tail = _vad?.flush();
    _vad = null;
    if (tail != null) _pending.add((pcm: tail, at: DateTime.now(), held: false));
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
    if (holdToTalk) {
      _hold.add(chunk);
      if (_hold.isHeld) _pushLevel(pcm16Rms(chunk));
      return;
    }
    _pushLevel(pcm16Rms(chunk));
    final gate = _gate;
    if (gate != null) {
      if (!gate.add(chunk)) return;
      // Synchronously, so no chunk falls between the gate and the VAD.
      _gate = null;
      log?.info('Voice: barge-in (A.V.A at '
          '${gate.echoPeak.toStringAsFixed(3)}, gate '
          '${gate.threshold.toStringAsFixed(3)})');
      _emit(VoiceBargeIn(echoPeak: gate.echoPeak, threshold: gate.threshold));
      _feedVad(gate.onset);
      return;
    }
    _feedVad(chunk);
  }

  void _feedVad(Uint8List chunk) {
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
      final now = DateTime.now();
      for (final u in utterances) {
        _pending.add((pcm: u, at: now, held: false));
      }
      _trimPending();
      unawaited(_drain());
    }
  }

  /// Best-effort backlog control (the hard guarantee is the age check in
  /// [_drain]): drop stale and surplus queued utterances so a real command is
  /// never stuck behind several seconds of chatter.
  void _trimPending() {
    final now = DateTime.now();
    final before = _pending.length;
    _pending.removeWhere((s) => now.difference(s.at) > _maxSegmentAge);
    while (_pending.length > _maxPendingDepth) {
      _pending.removeAt(0);
    }
    final dropped = before - _pending.length;
    if (dropped > 0) {
      log?.info('Voice: dropped $dropped stale/backlogged utterance(s)');
    }
  }

  /// Fixed pipeline audio format (mono 16-bit @ 16kHz — matches [pcm.dart]
  /// and every transcriber). Used only to report a captured segment's
  /// duration in the trace, not for decoding.
  static const _sampleRate = 16000;

  Future<void> _drain() async {
    if (_draining) return;
    _draining = true;
    try {
      while (_pending.isNotEmpty) {
        final seg = _pending.removeAt(0);
        final age = DateTime.now().difference(seg.at);
        if (age > _maxSegmentAge) {
          log?.info('Voice: skipped a stale utterance (${age.inMilliseconds}ms)');
          continue;
        }
        final muteGen = _muteGen;
        final fireGen = _fireGen;
        _emitPhase(VoiceListenerPhase.transcribing);

        final trace = TraceRecorder();
        trace.add('Mic', TraceStepStatus.ok,
            detail: seg.held ? 'Talk key held' : 'Continuous capture');
        final segmentMs = (seg.pcm.lengthInBytes / 2 / _sampleRate * 1000).round();
        trace.add('VAD', TraceStepStatus.ok,
            detail: seg.held
                ? '${segmentMs}ms, from the key going down to its release'
                : '${segmentMs}ms of speech captured');

        String text = '';
        try {
          text = await trace.step(
            'Speech-to-text',
            () => transcriber.transcribe(seg.pcm),
            detail: (t) => t.trim().isEmpty ? 'no speech recognised' : '"${t.trim()}"',
          );
        } catch (e) {
          // A transcriber must never wedge the pipeline on "transcribing".
          log?.warning('Transcription failed: $e');
        }
        clips?.save(seg.pcm, text.trim());
        // Muted / paused / a newer command fired while this was transcribing →
        // it may be A.V.A's own voice or stale chatter; drop it.
        if (!_muted &&
            !_paused &&
            muteGen == _muteGen &&
            fireGen == _fireGen &&
            text.trim().isNotEmpty) {
          _emit(VoiceTranscript(text.trim(), trace, held: seg.held));
        }
        _emitPhase(_running && (_hold.isHeld || (_vad?.isSpeaking ?? false))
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
