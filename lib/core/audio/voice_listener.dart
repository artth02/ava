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

  final _events = StreamController<VoiceEvent>.broadcast();
  final _levels = StreamController<double>.broadcast();
  StreamSubscription<Uint8List>? _sub;
  VoiceActivityDetector? _vad;
  final _pendingUtterances = <Uint8List>[];
  bool _draining = false;
  bool _running = false;
  String _language = 'en';
  double _level = 0;

  Stream<VoiceEvent> get events => _events.stream;

  /// Per-chunk mic RMS (0..1) while capturing; drops to 0 on [stop]. Drives the
  /// input-level meter. Broadcast, fires ~30–50×/s.
  Stream<double> get levels => _levels.stream;
  double get level => _level;
  bool get isRunning => _running;

  Future<void> start({String? deviceId, required String language}) async {
    if (_running) await stop();
    _language = language;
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

    _sub = stream.listen(
      _onAudio,
      onError: (Object e) => log?.warning('Mic stream error: $e'),
      onDone: () => log?.info('Mic stream ended'),
    );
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
        _emitPhase(VoiceListenerPhase.transcribing);
        final text = await transcriber.transcribe(pcm, language: _language);
        if (text.trim().isNotEmpty) {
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
