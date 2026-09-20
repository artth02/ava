import 'dart:async';

import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/voice_listener.dart';

/// A [VoiceListener] whose mic-level stream the test drives directly, for
/// widgets that follow the live level (voice bars).
class TestVoiceListener extends VoiceListener {
  TestVoiceListener()
      : super(
          mic: FakeMicrophoneService(),
          transcriber: FakeSpeechTranscriber(),
        );

  final controller = StreamController<double>.broadcast();

  @override
  Stream<double> get levels => controller.stream;
}
