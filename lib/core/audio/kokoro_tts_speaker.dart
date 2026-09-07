import '../../domain/entities/tts_voice.dart';
import '../../domain/tts_voice_catalog.dart';
import '../logging/console_log.dart';
import 'tts_speaker.dart';

/// Offline Kokoro-TTS (ONNX). The voice catalogue and selection UI are wired,
/// but the ONNX runtime + phonemiser are a later increment — [isAvailable]
/// stays false and [speak] is a logged no-op until then.
class KokoroTtsSpeaker implements TtsSpeaker {
  KokoroTtsSpeaker({this.log});

  final ConsoleLog? log;

  @override
  TtsEngine get engine => TtsEngine.kokoro;

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<List<TtsVoice>> voicesFor(String languageTag) async => [
        for (final v in kTtsVoiceCatalog)
          if (v.engine == TtsEngine.kokoro && v.languageTag == languageTag) v,
      ];

  @override
  Future<void> speak(
    String text, {
    required String voiceId,
    required String languageTag,
    required double volume,
  }) async {
    log?.warning('Kokoro TTS is not wired in this build — no speech emitted');
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
