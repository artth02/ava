import '../../domain/entities/audio_input_device.dart';
import 'microphone_service.dart';

/// Deterministic [MicrophoneService] for tests and headless runs.
class FakeMicrophoneService implements MicrophoneService {
  FakeMicrophoneService({
    this.permission = true,
    List<AudioInputDevice>? devices,
  }) : devices = devices ??
            const [
              AudioInputDevice(
                  id: 'default', label: 'System Default', isDefault: true),
              AudioInputDevice(id: 'mic-usb-01', label: 'USB Headset Mic'),
              AudioInputDevice(id: 'mic-array-01', label: 'Built-in Array'),
            ];

  bool permission;
  List<AudioInputDevice> devices;
  int requestCount = 0;

  @override
  Future<bool> hasPermission({bool request = false}) async {
    if (request) requestCount++;
    return permission;
  }

  @override
  Future<List<AudioInputDevice>> listDevices() async =>
      permission ? devices : const [];

  @override
  Future<void> dispose() async {}
}
