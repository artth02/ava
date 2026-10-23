import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/core/audio/barge_in_gate.dart';
import 'package:ava/core/audio/pcm.dart';
import 'package:flutter_test/flutter_test.dart';

/// [ms] of a 300 Hz tone whose RMS is about [rms] (0 = silence).
Uint8List _tone(int ms, {double rms = 0}) {
  final n = 16000 * ms ~/ 1000;
  final out = Uint8List(n * 2);
  final bd = ByteData.sublistView(out);
  final amp = rms * math.sqrt2;
  for (var i = 0; i < n; i++) {
    final v = (math.sin(2 * math.pi * 300 * i / 16000) * amp * 32767).round();
    bd.setInt16(i * 2, v, Endian.little);
  }
  return out;
}

/// Feeds [pcm] in 10 ms chunks (like a capture callback); true if it fired.
bool _feed(BargeInGate gate, Uint8List pcm) {
  var fired = false;
  for (var i = 0; i < pcm.length; i += 320) {
    final end = math.min(i + 320, pcm.length);
    if (gate.add(Uint8List.sublistView(pcm, i, end))) fired = true;
  }
  return fired;
}

void main() {
  test('A.V.A at a steady level never fires, however long it talks', () {
    final gate = BargeInGate(floorGate: 0.009)..playbackStarted();
    // A minute of a "reply" swinging between syllables and gaps.
    for (var i = 0; i < 300; i++) {
      expect(_feed(gate, _tone(120, rms: 0.08)), isFalse);
      expect(_feed(gate, _tone(80, rms: 0.02)), isFalse);
    }
    expect(gate.fired, isFalse);
    expect(gate.echoPeak, closeTo(0.08, 0.005));
  });

  test('nothing fires while calibrating, even a loud start', () {
    final gate = BargeInGate(floorGate: 0.009)..playbackStarted();
    expect(_feed(gate, _tone(480, rms: 0.3)), isFalse);
    expect(gate.isCalibrating, isTrue);
    // The calibration made the gate 2.5x the loud start.
    expect(_feed(gate, _tone(500, rms: 0.3)), isFalse);
    expect(gate.threshold, closeTo(0.75, 0.03));
  });

  test('the pilot clearly over the echo fires within the onset', () {
    final gate = BargeInGate(floorGate: 0.009)..playbackStarted();
    _feed(gate, _tone(600, rms: 0.05)); // calibrate on A.V.A
    expect(gate.fired, isFalse);
    final before = gate.frames;
    expect(_feed(gate, _tone(200, rms: 0.2)), isTrue);
    // Six 20 ms frames: 120 ms after the pilot got loud.
    expect(gate.firedAtFrame - before, gate.onsetFrames);
    expect(gate.add(_tone(100, rms: 0.2)), isFalse, reason: 'fires once');
  });

  test('a speaker-loud echo needs the pilot louder still', () {
    final gate = BargeInGate(floorGate: 0.009)..playbackStarted();
    _feed(gate, _tone(600, rms: 0.1));
    // Twice as loud as A.V.A is not enough with the 2.5x margin...
    expect(_feed(gate, _tone(500, rms: 0.2)), isFalse);
    // ...and that frame raised the echo estimate, not the run.
    expect(gate.echoPeak, closeTo(0.2, 0.01));
  });

  test('on a headset (no echo) ordinary speech fires', () {
    final gate = BargeInGate(floorGate: 0.009)..playbackStarted();
    _feed(gate, _tone(600, rms: 0.001));
    expect(gate.threshold, BargeInGate.kDefaultMinThreshold);
    expect(_feed(gate, _tone(200, rms: 0.04)), isTrue);
  });

  test('before playback starts nothing fires: nothing to talk over', () {
    final gate = BargeInGate(floorGate: 0.02);
    expect(gate.threshold, 0.02);
    // Room chatter through a long synthesis.
    expect(_feed(gate, _tone(10000, rms: 0.2)), isFalse);
    expect(gate.echoPeak, 0, reason: 'what came before is not echo');
    gate.playbackStarted();
    _feed(gate, _tone(600, rms: 0.002));
    expect(_feed(gate, _tone(200, rms: 0.05)), isTrue);
  });

  test('a short burst over the gate is not a barge-in', () {
    final gate = BargeInGate(floorGate: 0.009)..playbackStarted();
    _feed(gate, _tone(600, rms: 0.02));
    for (var i = 0; i < 20; i++) {
      expect(_feed(gate, _tone(80, rms: 0.3)), isFalse); // 4 frames
      expect(_feed(gate, _tone(40, rms: 0.01)), isFalse);
    }
  });

  test('onset holds the lead-in and the run that fired', () {
    final gate = BargeInGate(floorGate: 0.009)..playbackStarted();
    expect(gate.onset, isEmpty);
    _feed(gate, _tone(600, rms: 0.01));
    _feed(gate, _tone(200, rms: 0.2));
    final onset = gate.onset;
    // 5 lead frames + 6 run frames of 640 bytes, plus the chunk's remainder.
    expect(onset.length, greaterThanOrEqualTo(11 * 640));
    expect(pcm16Rms(onset, onset.length - 640), closeTo(0.2, 0.01));
  });
}
