import 'package:record/record.dart';

import '../../domain/entities/audio_input_device.dart';
import '../logging/console_log.dart';
import 'microphone_service.dart';

/// [MicrophoneService] backed by the `record` package (WASAPI on Windows,
/// AVFoundation on macOS, ALSA/PulseAudio on Linux).
class RecordMicrophoneService implements MicrophoneService {
  RecordMicrophoneService({this.log, AudioRecorder? recorder})
      : _recorder = recorder ?? AudioRecorder();

  final ConsoleLog? log;
  final AudioRecorder _recorder;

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
  Future<void> dispose() => _recorder.dispose();
}
