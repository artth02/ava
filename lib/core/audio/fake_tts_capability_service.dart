import 'tts_capability_service.dart';

class FakeTtsCapabilityService implements TtsCapabilityService {
  FakeTtsCapabilityService({this.kokoroModel = false, this.qwenVoice = false});

  bool kokoroModel;
  bool qwenVoice;

  @override
  Future<TtsCapabilities> probe() async =>
      TtsCapabilities(kokoroModel: kokoroModel, qwenVoice: qwenVoice);

  @override
  Future<String> appSupportDir() async => '/tmp/ava-support';

  @override
  Future<String> kokoroModelDir() async => '/tmp/ava-kokoro';
}
