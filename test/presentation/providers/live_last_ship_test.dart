import 'dart:async';

import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/platform/secret_protector_fake.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/live_link_provider.dart';
import 'package:ava/presentation/providers/telemetry_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:ava/presentation/providers/wearing_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const LiveShip _ship = (
  name: 'Pisces', className: 'x', poweredOff: false, landed: true, gear: null, doorsOpen: null,
  doorsLocked: null, lightsOn: false, hull: 100, shields: 80, shieldFaces: null, hydrogen: 87,
  quantumFuel: 96, weaponsReady: null, weapons: null, flares: null, noise: null, quantum: null,
  destination: null, secondsToArrival: null,
);

class _Game implements GameTelemetry {
  final frames = StreamController<LiveState>();
  @override
  Stream<LiveState> watch(String passphrase) => frames.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('asks about the ship after leaving it', () async {
    SharedPreferences.setMockInitialValues({'telemetry.enabled': true});
    final game = _Game();
    final container = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(SettingsStore(await SharedPreferences.getInstance())),
      secretProtectorProvider.overrideWithValue(FakeSecretProtector()),
      gameTelemetryProvider.overrideWithValue(game),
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
    game.frames.add(const LiveState(ship: _ship));
    await pumpEventQueue();
    game.frames.add(const LiveState());
    await pumpEventQueue();

    await runner.ask('how much fuel do I have?');

    expect(container.read(chatLogProvider).whereType<ProfileAnswer>().single.text, 'Hydrogen is at 87%, quantum at 96%.');
  });
}
