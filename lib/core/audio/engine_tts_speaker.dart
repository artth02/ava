import '../../domain/entities/tts_voice.dart';
import '../../domain/tts_voice_catalog.dart';
import 'tts_speaker.dart';

/// The app's reply voice: sends each line to the engine that owns the chosen
/// voice, so the rest of the app keeps one [TtsSpeaker] and one voice list.
/// [qwen] is null where the engine cannot run (it is a Windows program); its
/// voice is then not offered.
class EngineTtsSpeaker implements TtsSpeaker {
  EngineTtsSpeaker({required this.kokoro, this.qwen});

  final TtsSpeaker kokoro;
  final TtsSpeaker? qwen;

  TtsSpeaker? _forVoice(String voiceId) =>
      voiceById(voiceId)?.engine == TtsEngine.qwen ? qwen : kokoro;

  @override
  Future<bool> isAvailable() async => kokoro.isAvailable();

  /// Whether the engine behind [voiceId] can speak right now.
  Future<bool> isAvailableFor(String voiceId) async =>
      await _forVoice(voiceId)?.isAvailable() ?? false;

  @override
  Future<List<TtsVoice>> voicesFor(String languageTag) async => [
        ...await kokoro.voicesFor(languageTag),
        ...?await qwen?.voicesFor(languageTag),
      ];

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
    // One engine talks at a time: a reply on the other engine is cut off first.
    final target = _forVoice(voiceId);
    final other = identical(target, qwen) ? kokoro : qwen;
    await other?.stop();
    await target?.speak(
      text,
      voiceId: voiceId,
      languageTag: languageTag,
      volume: volume,
      speed: speed,
      pitch: pitch,
      onStart: onStart,
    );
  }

  @override
  Future<void> stop() async {
    await kokoro.stop();
    await qwen?.stop();
  }

  @override
  Future<void> setVolume(double volume) async {
    await kokoro.setVolume(volume);
    await qwen?.setVolume(volume);
  }

  @override
  Future<void> dispose() async {
    await kokoro.dispose();
    await qwen?.dispose();
  }
}

/// Whether [speaker] can say a line in [voiceId] right now: the engine behind
/// the voice, when [speaker] is the app's engine router.
Future<bool> canSpeakWith(TtsSpeaker speaker, String voiceId) =>
    speaker is EngineTtsSpeaker ? speaker.isAvailableFor(voiceId) : speaker.isAvailable();
