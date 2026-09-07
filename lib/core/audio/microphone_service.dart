import '../../domain/entities/audio_input_device.dart';

/// Layer 1 device access: enumerate capture devices and check OS permission.
///
/// This is *device selection only* — capturing the stream lands with the STT
/// increment. The selected [AudioInputDevice.id] is what the future recorder
/// will open.
abstract interface class MicrophoneService {
  /// Whether the app may capture audio. Pass [request] to trigger the OS
  /// permission prompt when it has not been answered yet.
  Future<bool> hasPermission({bool request = false});

  /// Available input devices. Empty when none are connected or permission is
  /// denied. Never throws for the "no devices" case.
  Future<List<AudioInputDevice>> listDevices();

  Future<void> dispose();
}
