import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/tts_voice.dart';
import 'kokoro_synth.dart' show KokoroModelFiles;

/// Runtime facts that decide whether the reply voices are usable right now
/// (ADR-04).
class TtsCapabilities {
  const TtsCapabilities({required this.kokoroModel});

  /// The Kokoro model folder is installed (`<app-support>/kokoro/`).
  final bool kokoroModel;

  /// Every voice is a Kokoro voice: ready once the model is on disk.
  VoiceAvailability availabilityOf(TtsVoice voice) =>
      kokoroModel ? VoiceAvailability.ready : VoiceAvailability.needsModel;

  static const none = TtsCapabilities(kokoroModel: false);
}

abstract interface class TtsCapabilityService {
  Future<TtsCapabilities> probe();

  /// Directory Kokoro weights are expected in (shown in the UI hint).
  Future<String> kokoroModelDir();
}

class DefaultTtsCapabilityService implements TtsCapabilityService {
  const DefaultTtsCapabilityService();

  @override
  Future<TtsCapabilities> probe() async =>
      TtsCapabilities(kokoroModel: await _hasKokoro());

  @override
  Future<String> kokoroModelDir() async =>
      p.join((await getApplicationSupportDirectory()).path, 'kokoro');

  Future<bool> _hasKokoro() async {
    try {
      return KokoroModelFiles.locate(await kokoroModelDir()) != null;
    } catch (_) {
      return false;
    }
  }
}
