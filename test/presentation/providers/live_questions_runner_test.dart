import 'dart:async';

import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/platform/secret_protector_fake.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/live_link_provider.dart';
import 'package:ava/presentation/providers/telemetry_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:ava/presentation/providers/wearing_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Game implements GameTelemetry {
  @override
  // Stays open, as the game's stream does.
  Stream<LiveState> watch(String passphrase) => (StreamController<LiveState>()..add(const LiveState(
        place: (
          name: 'Levski',
          system: 'Nyx',
          jurisdiction: null,
          armistice: false,
          temperature: null,
          radiation: null,
          breathable: null,
          pressure: null,
          gravity: null,
        ),
      ))).stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a typed question about right now is answered from the game', () async {
    SharedPreferences.setMockInitialValues({'telemetry.enabled': true});
    final container = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(SettingsStore(await SharedPreferences.getInstance())),
      secretProtectorProvider.overrideWithValue(FakeSecretProtector()),
      gameTelemetryProvider.overrideWithValue(_Game()),
      gameRunningProvider.overrideWith((ref) => Stream.value(true)),
      wearingProvider.overrideWith((ref) async => null),
      ttsSpeakerProvider.overrideWith((ref) => FakeTtsSpeaker()),
      microphoneServiceProvider.overrideWithValue(FakeMicrophoneService()),
      textEmbedderProvider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);
    container.listen(liveLinkProvider, (_, _) {});
    final runner = container.read(commandRunnerProvider.notifier);
    await container.read(telemetryPassphraseProvider.notifier).save('word');
    await pumpEventQueue();

    await runner.ask('where am I?');

    expect(container.read(chatLogProvider).whereType<ProfileAnswer>().single.text, "You're at Levski, Nyx.");
  });
}
