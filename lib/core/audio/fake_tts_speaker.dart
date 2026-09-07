import '../../domain/entities/tts_voice.dart';
import 'tts_speaker.dart';

typedef SpokenLine = ({String text, String voiceId, double volume});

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
      [for (final v in _voices) if (v.languageTag == languageTag) v];

  @override
  Future<void> speak(
    String text, {
    required String voiceId,
    required String languageTag,
    required double volume,
  }) async {
    spoken.add((text: text, voiceId: voiceId, volume: volume));
  }

  @override
  Future<void> stop() async => stopCount++;

  @override
  Future<void> dispose() async {}
}
