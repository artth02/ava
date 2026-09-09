import 'dart:async';
import 'dart:typed_data';

import '../logging/console_log.dart';
import 'microphone_service.dart';
import 'pcm.dart';

/// Opens the mic purely to report input RMS — no VAD, no transcription.
///
/// Used by the microphone settings meter so the user can verify capture and
/// see where their voice sits relative to the VAD trigger line *before* arming
/// continuous listening.
///
/// Must be given its **own** [MicrophoneService] instance, never the one the
/// listening pipeline uses. Even with distinct handles the probe must not
/// capture while continuous listening is enabled — two `record` sessions on one
/// macOS device drop each other. The meter (`MicLevelMeter`) gates it on the
/// continuous-listening toggle, not on the pipeline's `running` flag (which lags
/// while the whisper server boots).
class MicLevelProbe {
  MicLevelProbe({required this.mic, this.log});

  final MicrophoneService mic;
  final ConsoleLog? log;

  final _levels = StreamController<double>.broadcast();
  StreamSubscription<Uint8List>? _sub;
  double _level = 0;

  Stream<double> get levels => _levels.stream;
  double get level => _level;
  bool get isRunning => _sub != null;

  Future<void> start({String? deviceId}) async {
    await stop();
    final Stream<Uint8List> stream;
    try {
      stream = await mic.startStream(deviceId: deviceId);
    } catch (e) {
      log?.warning('Mic meter could not open the device: $e');
      rethrow;
    }
    _sub = stream.listen(
      (chunk) => _push(pcm16Rms(chunk)),
      onError: (Object e) => log?.warning('Mic meter stream error: $e'),
      onDone: () => _push(0),
    );
  }

  Future<void> stop() async {
    if (_sub == null) return;
    await _sub!.cancel();
    _sub = null;
    await mic.stopStream();
    _push(0);
  }

  Future<void> dispose() async {
    await stop();
    await _levels.close();
  }

  void _push(double v) {
    _level = v;
    if (!_levels.isClosed) _levels.add(v);
  }
}
