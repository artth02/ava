import 'dart:async';

import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/platform/secret_protector_fake.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/game/domain/telemetry/warning_kinds.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/live_link_provider.dart';
import 'package:ava/presentation/providers/spoken_warning_kinds_provider.dart';
import 'package:ava/presentation/providers/telemetry_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:ava/presentation/providers/wearing_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

LiveShip _ship({required int hull, int shields = 100}) => (
      name: 'Pisces', className: 'x', poweredOff: false, landed: false, gear: null, doorsOpen: null,
      doorsLocked: null, lightsOn: false, hull: hull, shields: shields, shieldFaces: null, hydrogen: 87,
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

  Future<ProviderContainer> start(Map<String, Object> stored, _Game game) async {
    SharedPreferences.setMockInitialValues(stored);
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
    return container;
  }

  test('every warning is on until switched off, and the choice is kept', () async {
    final container = await start({}, _Game());
    expect(container.read(spokenWarningKindsProvider), {...WarningKind.values});

    final kinds = container.read(spokenWarningKindsProvider.notifier);
    await kinds.set([WarningKind.hull, WarningKind.fuel], on: false);
    expect(container.read(spokenWarningKindsProvider), isNot(contains(WarningKind.hull)));
    expect(container.read(settingsStoreProvider).spokenWarningsOff, ['hull', 'fuel']);

    await kinds.set([WarningKind.fuel], on: true);
    expect(container.read(settingsStoreProvider).spokenWarningsOff, ['hull']);

    await kinds.reset();
    expect(container.read(spokenWarningKindsProvider), {...WarningKind.values});
    expect(container.read(settingsStoreProvider).spokenWarningsOff, isEmpty);
  });

  test('a stored choice is read back, and an unknown name is ignored', () async {
    final container = await start({'telemetry.spokenWarnings.off': ['radiation', 'gone']}, _Game());
    expect(container.read(spokenWarningKindsProvider), {...WarningKind.values}..remove(WarningKind.radiation));
  });

  test('a warning switched off is not said, the others are', () async {
    final game = _Game();
    final container = await start({
      'telemetry.enabled': true,
      'telemetry.spokenWarnings': true,
      'telemetry.spokenWarnings.off': ['hull'],
    }, game);
    container.listen(liveLinkProvider, (_, _) {});
    await container.read(telemetryPassphraseProvider.notifier).save('word');
    await pumpEventQueue();

    // Shields are only watched once they have been up.
    game.frames.add(LiveState(ship: _ship(hull: 100)));
    await pumpEventQueue();
    game.frames.add(LiveState(ship: _ship(hull: 55, shields: 20)));
    await pumpEventQueue();

    final said = container.read(chatLogProvider).whereType<LiveWarningSaid>().map((m) => m.text);
    expect(said, ['Shields at 20 percent.']);
  });
}
