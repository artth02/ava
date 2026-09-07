import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/fake_microphone_service.dart';
import '../../core/audio/microphone_service.dart';
import '../../core/audio/record_microphone_service.dart';
import '../../domain/entities/audio_input_device.dart';
import 'app_providers.dart';

final microphoneServiceProvider = Provider<MicrophoneService>((ref) {
  final isDesktop =
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  final MicrophoneService service = isDesktop
      ? RecordMicrophoneService(log: ref.watch(consoleLogProvider))
      : FakeMicrophoneService();
  ref.onDispose(service.dispose);
  return service;
});

/// True once the OS has granted microphone access. Invalidate to re-check.
final micPermissionProvider = FutureProvider<bool>(
  (ref) => ref.watch(microphoneServiceProvider).hasPermission(),
);

/// Enumerated input devices. Re-runs when [micPermissionProvider] changes;
/// invalidate directly for a manual refresh.
final inputDevicesProvider = FutureProvider<List<AudioInputDevice>>((ref) async {
  await ref.watch(micPermissionProvider.future);
  return ref.watch(microphoneServiceProvider).listDevices();
});

/// The user's chosen microphone (null = follow OS default). Persisted.
final selectedMicProvider =
    AsyncNotifierProvider<SelectedMic, AudioInputDevice?>(SelectedMic.new);

class SelectedMic extends AsyncNotifier<AudioInputDevice?> {
  @override
  Future<AudioInputDevice?> build() async {
    final store = ref.watch(settingsStoreProvider);
    final devices = await ref.watch(inputDevicesProvider.future);
    final savedId = store.selectedMicId;
    if (savedId == null) return null;
    for (final d in devices) {
      if (d.id == savedId) return d;
    }
    return null; // saved device no longer present
  }

  Future<void> select(AudioInputDevice? device) async {
    final store = ref.read(settingsStoreProvider);
    await store.setSelectedMicId(device?.id);
    state = AsyncData(device);
    ref.read(consoleLogProvider).info(
          device == null
              ? 'Microphone: OS default'
              : 'Microphone: ${device.label}',
        );
  }

  Future<void> grantPermission() async {
    await ref.read(microphoneServiceProvider).hasPermission(request: true);
    ref.invalidate(micPermissionProvider);
  }

  void refreshDevices() => ref.invalidate(inputDevicesProvider);
}
