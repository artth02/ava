import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/mic_level_probe.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _tone(int ms, double amp) {
  final n = 16000 * ms ~/ 1000;
  final out = Uint8List(n * 2);
  final bd = ByteData.sublistView(out);
  for (var i = 0; i < n; i++) {
    bd.setInt16(
      i * 2,
      (math.sin(2 * math.pi * 300 * i / 16000) * amp * 32767).round(),
      Endian.little,
    );
  }
  return out;
}

void main() {
  test('probe streams RMS while running, releases device on stop', () async {
    final mic = FakeMicrophoneService();
    final probe = MicLevelProbe(mic: mic);
    addTearDown(probe.dispose);

    final seen = <double>[];
    probe.levels.listen(seen.add);

    await probe.start(deviceId: 'mic-usb-01');
    expect(mic.isStreaming, isTrue);
    expect(mic.lastDeviceId, 'mic-usb-01');

    mic.emit(_tone(60, 0.4));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(seen.last, greaterThan(0.1));

    await probe.stop();
    expect(mic.isStreaming, isFalse);
    expect(probe.level, 0);
  });
}
