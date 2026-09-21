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
class FakeTtsSpeaker implements TtsSpeaker {
  FakeTtsSpeaker({
    this.engine = TtsEngine.system,
    this.available = true,
    List<TtsVoice>? voices,
  }) : _voices = voices ?? const [];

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
  }) async {
    spoken.add((
      text: text,
      voiceId: voiceId,
      languageTag: languageTag,
      volume: volume,
      speed: speed,
      pitch: pitch,
    ));
  }

  @override
  Future<void> stop() async => stopCount++;

  @override
  Future<void> dispose() async {}
}
