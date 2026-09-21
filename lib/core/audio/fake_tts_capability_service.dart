import 'tts_capability_service.dart';

class FakeTtsCapabilityService implements TtsCapabilityService {
  FakeTtsCapabilityService({this.network = true, this.kokoroModel = false});

  bool network;
  bool kokoroModel;

  @override
  Future<TtsCapabilities> probe() async =>
      TtsCapabilities(network: network, kokoroModel: kokoroModel);

  @override
  Future<String> kokoroModelDir() async => '/tmp/ava-kokoro';
}
