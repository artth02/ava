import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/fake_tts_capability_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/audio/mic_level_probe.dart';
import 'package:ava/core/platform/global_hotkey_hook_fake.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/domain/tts_voice_catalog.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'pipeline_overrides.dart';

/// Everything the voice side of the app touches on the operating system, faked:
/// microphone, mic-level meter, speech engine, text-to-speech, key injection and
/// the game-focus check. Screens mounted with these run the real providers and
/// widgets against deterministic stand-ins.
List<Override> voiceEdges({
  FakeMicrophoneService? mic,
  FakeSpeechTranscriber? stt,
  FakeTtsCapabilityService? tts,
  FakeGlobalHotkeyHook? hook,
  FakeTtsSpeaker? speaker,
}) =>
    [
      microphoneServiceProvider.overrideWithValue(mic ?? FakeMicrophoneService()),
      micLevelProbeProvider.overrideWith(
        (ref) => MicLevelProbe(mic: FakeMicrophoneService()),
      ),
      speechTranscriberProvider.overrideWithValue(stt ?? FakeSpeechTranscriber()),
      speechEngineBootProvider.overrideWith((ref) async {}),
      ttsCapabilityServiceProvider
          .overrideWithValue(tts ?? FakeTtsCapabilityService()),
      ttsSpeakerProvider.overrideWith(
        (ref) => speaker ?? FakeTtsSpeaker(voices: kTtsVoiceCatalog),
      ),
      hotkeyHookProvider.overrideWithValue(hook ?? FakeGlobalHotkeyHook()),
      pushToTalkSupportedProvider.overrideWithValue(true),
      inputInjectorProvider.overrideWithValue(FakeInputInjector()),
      testShipLexiconOverride,
      testFocusGuardOverride,
    ];
