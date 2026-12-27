import 'tts_capability_service.dart';

class FakeTtsCapabilityService implements TtsCapabilityService {
  FakeTtsCapabilityService({this.kokoroModel = false});

  bool kokoroModel;

  @override
  Future<TtsCapabilities> probe() async =>
      TtsCapabilities(kokoroModel: kokoroModel);

  @override
  Future<String> kokoroModelDir() async => '/tmp/ava-kokoro';
}
