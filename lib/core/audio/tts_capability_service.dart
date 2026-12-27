import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/tts_voice.dart';
import 'kokoro_synth.dart' show KokoroModelFiles;
import 'qwen_files.dart';

/// Runtime facts that decide whether the reply voices are usable right now
/// (ADR-04).
class TtsCapabilities {
  const TtsCapabilities({required this.kokoroModel, this.qwenVoice = false});

  /// The Kokoro model folder is installed (`<app-support>/kokoro/`).
  final bool kokoroModel;

  /// The Qwen voice server and its two model files are installed.
  final bool qwenVoice;

  /// Whether the engine behind [voice] has what it needs on disk.
  bool canSpeak(TtsVoice voice) => switch (voice.engine) {
        TtsEngine.kokoro => kokoroModel,
        TtsEngine.qwen => qwenVoice,
      };

  /// Ready once its engine's files are on disk.
  VoiceAvailability availabilityOf(TtsVoice voice) =>
      canSpeak(voice) ? VoiceAvailability.ready : VoiceAvailability.needsModel;

  static const none = TtsCapabilities(kokoroModel: false);
}

abstract interface class TtsCapabilityService {
  Future<TtsCapabilities> probe();

  /// Directory Kokoro weights are expected in (shown in the UI hint).
  Future<String> kokoroModelDir();

  /// The app-support folder the Qwen program (`bin/qwen/`) and models
  /// (`qwen/`) live under.
  Future<String> appSupportDir();
}

class DefaultTtsCapabilityService implements TtsCapabilityService {
  const DefaultTtsCapabilityService();

  @override
  Future<TtsCapabilities> probe() async => TtsCapabilities(
        kokoroModel: await _hasKokoro(),
        qwenVoice: await _hasQwen(),
      );

  @override
  Future<String> appSupportDir() async =>
      (await getApplicationSupportDirectory()).path;

  @override
  Future<String> kokoroModelDir() async => p.join(await appSupportDir(), 'kokoro');

  Future<bool> _hasQwen() async {
    try {
      return QwenFiles.locate(await appSupportDir()) != null;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _hasKokoro() async {
    try {
      return KokoroModelFiles.locate(await kokoroModelDir()) != null;
    } catch (_) {
      return false;
    }
  }
}
