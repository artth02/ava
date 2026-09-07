import 'dart:typed_data';

import 'package:record/record.dart';

import '../../domain/entities/audio_input_device.dart';
import '../logging/console_log.dart';
import 'microphone_service.dart';

/// [MicrophoneService] backed by the `record` package (WASAPI on Windows,
/// AVFoundation on macOS, ALSA/PulseAudio on Linux).
class RecordMicrophoneService implements MicrophoneService {
  RecordMicrophoneService({this.log, AudioRecorder? recorder})
      : _recorder = recorder ?? AudioRecorder();

  static const int sampleRate = 16000;

  final ConsoleLog? log;
  final AudioRecorder _recorder;

  bool _streaming = false;

  @override
  bool get isStreaming => _streaming;

  @override
  Future<bool> hasPermission({bool request = false}) async {
    try {
      return await _recorder.hasPermission(request: request);
    } catch (e) {
      log?.warning('Mic permission check failed: $e');
      return false;
    }
  }

  @override
  Future<List<AudioInputDevice>> listDevices() async {
    try {
      final devices = await _recorder.listInputDevices();
      return [
        for (final d in devices)
          AudioInputDevice(id: d.id, label: d.label.isEmpty ? d.id : d.label),
      ];
    } catch (e) {
      log?.warning('Mic enumeration failed: $e');
      return const [];
    }
  }

  @override
  Future<Stream<Uint8List>> startStream({String? deviceId}) async {
    await stopStream();
    final config = RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: sampleRate,
      numChannels: 1,
      // Raw HAL capture. AEC/NS route through the macOS voice-processing I/O
      // unit, which under `record` drops the PCM stream mid-session
      // ("Mic stream ended") and crushes quiet speech below the VAD floor.
      // Revisit AEC once TTS playback exists and needs echo cancellation.
      echoCancel: false,
      noiseSuppress: false,
      device: deviceId == null
          ? null
          : InputDevice(id: deviceId, label: deviceId),
    );
    final stream = await _recorder.startStream(config);
    _streaming = true;
    return stream;
  }

  @override
  Future<void> stopStream() async {
    if (!_streaming) return;
    _streaming = false;
    try {
      await _recorder.stop();
    } catch (e) {
      log?.warning('Mic stop failed: $e');
    }
  }

  @override
  Future<void> dispose() async {
    await stopStream();
    await _recorder.dispose();
  }
}
