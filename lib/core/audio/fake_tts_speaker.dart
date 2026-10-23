import 'dart:async';

import '../../domain/entities/tts_voice.dart';
import 'tts_speaker.dart';

typedef SpokenLine = ({
  String text,
  String voiceId,
  String languageTag,
  double volume,
  double speed,
  double pitch,
});

/// Records what it was asked to say. Used off-desktop and in tests.
///
/// By default a line "plays" instantly. With [holdPlayback] each [speak] starts
/// (calls `onStart`) and then stays playing until [finishPlayback] or [stop],
/// so a test can act while A.V.A is talking.
class FakeTtsSpeaker implements TtsSpeaker {
  FakeTtsSpeaker({
    this.engine = TtsEngine.system,
    this.available = true,
    this.holdPlayback = false,
    List<TtsVoice>? voices,
  }) : _voices = voices ?? const [];

  final bool holdPlayback;
  Completer<void>? _playing;

  /// A line is playing ([holdPlayback] only).
  bool get isPlaying => _playing != null;

  /// End the held line as if it had played to the end.
  void finishPlayback() {
    _playing?.complete();
    _playing = null;
  }

  @override
  final TtsEngine engine;
  bool available;
  final List<TtsVoice> _voices;

  final List<SpokenLine> spoken = [];
  int stopCount = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<TtsVoice>> voicesFor(String languageTag) async =>
      [for (final v in _voices) if (sameLanguage(v.languageTag, languageTag)) v];

  @override
  Future<void> speak(
    String text, {
    required String voiceId,
    required String languageTag,
    required double volume,
    double speed = 1.0,
    double pitch = 0.0,
    void Function()? onStart,
  }) async {
    spoken.add((
      text: text,
      voiceId: voiceId,
      languageTag: languageTag,
      volume: volume,
      speed: speed,
      pitch: pitch,
    ));
    onStart?.call();
    if (!holdPlayback) return;
    finishPlayback();
    final playing = _playing = Completer<void>();
    await playing.future;
  }

  @override
  Future<void> stop() async {
    stopCount++;
    finishPlayback();
  }

  /// Every [setVolume] call, in order.
  final List<double> volumes = [];

  @override
  Future<void> setVolume(double volume) async => volumes.add(volume);

  @override
  Future<void> dispose() async {}
}
