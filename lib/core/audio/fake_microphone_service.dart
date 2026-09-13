import 'dart:async';
import 'dart:typed_data';

import '../../domain/entities/audio_input_device.dart';
import 'microphone_service.dart';

/// Deterministic [MicrophoneService] for tests and headless runs.
class FakeMicrophoneService implements MicrophoneService {
  FakeMicrophoneService({
    this.permission = true,
    this.failStart = false,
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

  /// Makes [startStream] throw, simulating a device-open failure.
  bool failStart;

  StreamController<Uint8List>? _controller;
  String? lastDeviceId;

  @override
  bool get isStreaming => _controller != null;

  @override
  Future<bool> hasPermission({bool request = false}) async {
    if (request) requestCount++;
    return permission;
  }

  @override
  Future<List<AudioInputDevice>> listDevices() async =>
      permission ? devices : const [];

  @override
  Future<Stream<Uint8List>> startStream({String? deviceId}) async {
    if (failStart) throw Exception('fake mic could not open device');
    await stopStream();
    lastDeviceId = deviceId;
    _controller = StreamController<Uint8List>();
    return _controller!.stream;
  }

  /// Push audio into the fake stream (tests).
  void emit(Uint8List pcm) => _controller?.add(pcm);

  /// Simulate the OS dropping the capture (device unplug, engine fault): the
  /// stream closes without [stopStream] being called.
  void endStream() {
    _controller?.close();
    _controller = null;
  }

  @override
  Future<void> stopStream() async {
    await _controller?.close();
    _controller = null;
  }

  @override
  Future<void> dispose() async => stopStream();
}
