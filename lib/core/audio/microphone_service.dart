import 'dart:typed_data';

import '../../domain/entities/audio_input_device.dart';

/// Layer 1 device access: enumerate capture devices, check OS permission, and
/// stream raw audio for the continuous-listening pipeline.
abstract interface class MicrophoneService {
  /// Whether the app may capture audio. Pass [request] to trigger the OS
  /// permission prompt when it has not been answered yet.
  Future<bool> hasPermission({bool request = false});

  /// Available input devices. Empty when none are connected or permission is
  /// denied. Never throws for the "no devices" case.
  Future<List<AudioInputDevice>> listDevices();

  /// Opens a mono 16 kHz PCM16LE stream from [deviceId] (null = OS default).
  /// Raw HAL capture — platform AEC / noise suppression are **off** (they route
  /// through the macOS voice-processing I/O unit, which drops the `record`
  /// stream mid-session). Call [stopStream] to release the device.
  ///
  /// Implementations must serialize start/stop: one native session per service,
  /// and overlapping callers must not both enter the platform start call.
  Future<Stream<Uint8List>> startStream({String? deviceId});

  Future<void> stopStream();

  bool get isStreaming;

  Future<void> dispose();
}
