import 'package:ava/core/platform/secret_protector_fake.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/telemetry_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Refusing implements GameTelemetry {
  var tries = 0;

  @override
  Stream<LiveState> watch(String passphrase) {
    tries++;
    return Stream.error(const TelemetryFailure(TelemetryFailureKind.refused));
  }
}

void main() {
  test('saving the passphrase connects, saving it again tries again', () async {
    SharedPreferences.setMockInitialValues({});
    final game = _Refusing();
    final container = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(SettingsStore(await SharedPreferences.getInstance())),
      secretProtectorProvider.overrideWithValue(FakeSecretProtector()),
      gameTelemetryProvider.overrideWithValue(game),
      gameRunningProvider.overrideWith((ref) => Stream.value(true)),
    ]);
    addTearDown(container.dispose);
    await container.read(telemetryEnabledProvider.notifier).set(true);
    container.listen(telemetryProvider, (_, _) {});

    await container.read(telemetryPassphraseProvider.notifier).save(' word ');
    await pumpEventQueue();
    await container.read(telemetryPassphraseProvider.notifier).save('word');
    await pumpEventQueue();

    expect(game.tries, 2);
    expect(container.read(telemetryPassphraseProvider), 'word');
  });
}
