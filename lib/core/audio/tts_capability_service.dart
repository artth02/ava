import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/tts_voice.dart';

/// Runtime facts that decide which voices are usable right now (ADR-04).
class TtsCapabilities {
  const TtsCapabilities({required this.network, required this.kokoroModel});

  /// A route to the Edge TTS endpoint exists.
  final bool network;

  /// Kokoro ONNX weights are present on disk.
  final bool kokoroModel;

  VoiceAvailability availabilityOf(TtsVoice voice) => switch (voice.engine) {
        TtsEngine.edge =>
          network ? VoiceAvailability.ready : VoiceAvailability.needsNetwork,
        TtsEngine.kokoro =>
          kokoroModel ? VoiceAvailability.ready : VoiceAvailability.needsModel,
        TtsEngine.system => VoiceAvailability.ready,
      };

  static const none = TtsCapabilities(network: false, kokoroModel: false);
}

abstract interface class TtsCapabilityService {
  Future<TtsCapabilities> probe();

  /// Directory Kokoro weights are expected in (shown in the UI hint).
  Future<String> kokoroModelDir();
}

class DefaultTtsCapabilityService implements TtsCapabilityService {
  const DefaultTtsCapabilityService();

  static const _edgeHost = 'speech.platform.bing.com';
  static const _kokoroModel = 'kokoro-v1.0.onnx';
  static const _kokoroVoices = 'voices-v1.0.bin';

  @override
  Future<TtsCapabilities> probe() async {
    final results = await Future.wait([_hasNetwork(), _hasKokoro()]);
    return TtsCapabilities(network: results[0], kokoroModel: results[1]);
  }

  @override
  Future<String> kokoroModelDir() async =>
      p.join((await getApplicationSupportDirectory()).path, 'voices');

  Future<bool> _hasNetwork() async {
    try {
      final r = await InternetAddress.lookup(_edgeHost)
          .timeout(const Duration(seconds: 2));
      return r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _hasKokoro() async {
    try {
      final dir = await kokoroModelDir();
      return File(p.join(dir, _kokoroModel)).existsSync() &&
          File(p.join(dir, _kokoroVoices)).existsSync();
    } catch (_) {
      return false;
    }
  }
}
