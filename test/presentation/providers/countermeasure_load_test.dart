import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/game/domain/telemetry/live_focus.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/countermeasure_load_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

LiveShip _ship(String className, {int? flares, int? noise}) => (
      name: className, className: className, poweredOff: false, landed: false, gear: null, doorsOpen: null,
      doorsLocked: null, lightsOn: false, hull: 100, shields: 80, shieldFaces: null, hydrogen: 87,
      quantumFuel: 96, weaponsReady: null, weapons: null, flares: flares, noise: noise, quantum: null,
      destination: null, secondsToArrival: null,
    );

void main() {
  test('keeps the most seen while aboard one ship', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(SettingsStore(await SharedPreferences.getInstance())),
    ]);
    addTearDown(container.dispose);
    final load = container.read(countermeasureLoadProvider.notifier);

    load.seen(_ship('a', flares: 48, noise: 5));
    load.seen(_ship('a', flares: 12, noise: null));
    expect(container.read(countermeasureLoadProvider), (ship: 'a', flares: 48, noise: 5));

    load.seen(_ship('b', flares: 8, noise: 2));
    expect(container.read(countermeasureLoadProvider), (ship: 'b', flares: 8, noise: 2));

    load.seen(null);
    expect(container.read(countermeasureLoadProvider), isNull);
  });

  test('low is none or a quarter and under', () {
    expect(countermeasureLevel(null, 48), LiveLevel.normal);
    expect(countermeasureLevel(0, 0), LiveLevel.warn);
    expect(countermeasureLevel(12, 48), LiveLevel.warn);
    expect(countermeasureLevel(13, 48), LiveLevel.normal);
  });
}
