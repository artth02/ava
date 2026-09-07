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
  int _muteGen = 0;
  String _language = 'en';
  String? _deviceId;
  double _level = 0;
  int _restarts = 0;
  DateTime _streamStartedAt = DateTime.now();

  Stream<VoiceEvent> get events => _events.stream;
  bool get isMuted => _muted;

  /// Ignore captured audio until [unmute]. Used while A.V.A is speaking so its
  /// own TTS is not transcribed back into a command (feedback loop). Drops any
  /// half-captured or queued utterance and the in-flight transcription.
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

  /// Per-chunk mic RMS (0..1) while capturing; drops to 0 on [stop]. Drives the
  /// input-level meter. Broadcast, fires ~30–50×/s.
  Stream<double> get levels => _levels.stream;
  double get level => _level;
  bool get isRunning => _running;

  Future<void> start({String? deviceId, required String language}) async {
    if (_running) await stop();
    _language = language;
    _deviceId = deviceId;
    _restarts = 0;
    _vad = _vadFactory();

    final Stream<Uint8List> stream;
    try {
      stream = await mic.startStream(deviceId: deviceId);
    } catch (e) {
      log?.error('Could not open microphone stream: $e');
      rethrow;
    }

    _running = true;
    _emitPhase(VoiceListenerPhase.listening);
    log?.info('Voice trigger: listening (lang=$language)');
    _listen(stream);
  }

  void _listen(Stream<Uint8List> stream) {
    _streamStartedAt = DateTime.now();
    _sub = stream.listen(
      _onAudio,
      onError: (Object e) => log?.warning('Mic stream error: $e'),
      onDone: _onStreamClosed,
    );
  }

  /// The mic stream ended. Expected during [stop]; otherwise the device dropped
  /// out from under us — rebuild the capture a few times before giving up.
  Future<void> _onStreamClosed() async {
    if (!_running) return; // stop() closed it — nothing to do

    // A stream that ran a while before dying is a fresh fault, not a flap.
    if (DateTime.now().difference(_streamStartedAt) > const Duration(seconds: 5)) {
      _restarts = 0;
    }

    if (_restarts >= _maxRestarts) {
      log?.error('Mic capture keeps dropping — turn continuous listening off '
          'and on to retry.');
      _running = false;
      await mic.stopStream();
      _pushLevel(0);
      _emitPhase(VoiceListenerPhase.stopped);
      return;
    }

    _restarts++;
    log?.warning('Mic stream ended — restarting capture ($_restarts/'
        '$_maxRestarts)');
    await _sub?.cancel();
    _sub = null;
    await Future<void>.delayed(_restartDelay);
    if (!_running) return;

    try {
      _vad = _vadFactory();
      _listen(await mic.startStream(deviceId: _deviceId));
      _emitPhase(VoiceListenerPhase.listening);
    } catch (e) {
      log?.error('Mic restart failed: $e');
      await _onStreamClosed();
    }
  }

  Future<void> stop() async {
    if (!_running) return;
    _running = false;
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
    if (_muted) return;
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
        final text = await transcriber.transcribe(pcm, language: _language);
        // Muted (or a mute toggled) while this was transcribing → it may be
        // A.V.A's own voice; drop it.
        if (!_muted && gen == _muteGen && text.trim().isNotEmpty) {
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
