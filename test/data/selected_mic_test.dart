import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/microphone_service.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/domain/entities/audio_input_device.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> container(MicrophoneService svc) async {
    final store = await SettingsStore.open();
    final c = ProviderContainer(
      overrides: [
        microphoneServiceProvider.overrideWithValue(svc),
        settingsStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('no saved preference -> OS default (null)', () async {
    final c = await container(FakeMicrophoneService());
    expect(await c.read(selectedMicProvider.future), isNull);
  });

  test('selection persists and is restored by a fresh container', () async {
    final c1 = await container(FakeMicrophoneService());
    await c1.read(selectedMicProvider.future);
    await c1.read(selectedMicProvider.notifier).select(
          const AudioInputDevice(id: 'mic-usb-01', label: 'USB Headset Mic'),
        );

    final c2 = await container(FakeMicrophoneService());
    final restored = await c2.read(selectedMicProvider.future);
    expect(restored?.id, 'mic-usb-01');
  });

  test('saved device no longer present -> null', () async {
    SharedPreferences.setMockInitialValues(
      {'audio.input.deviceId': 'ghost-device'},
    );
    final c = await container(FakeMicrophoneService());
    expect(await c.read(selectedMicProvider.future), isNull);
  });

  test('permission denied -> empty device list', () async {
    final c = await container(FakeMicrophoneService(permission: false));
    expect(await c.read(inputDevicesProvider.future), isEmpty);
  });

  test('grantPermission re-checks and re-enumerates', () async {
    final svc = FakeMicrophoneService(permission: false);
    final c = await container(svc);
    expect(await c.read(inputDevicesProvider.future), isEmpty);

    svc.permission = true;
    await c.read(selectedMicProvider.notifier).grantPermission();

    expect(svc.requestCount, 1);
    expect(await c.read(inputDevicesProvider.future), isNotEmpty);
  });
}
