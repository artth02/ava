import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/core/audio/pcm.dart';
import 'package:ava/core/audio/voice_activity_detector.dart';
import 'package:flutter_test/flutter_test.dart';

const _rate = 16000;

Uint8List _pcm(int ms, {double amp = 0.0}) {
  final n = _rate * ms ~/ 1000;
  final out = Uint8List(n * 2);
  final bd = ByteData.sublistView(out);
  for (var i = 0; i < n; i++) {
    final v = amp == 0
        ? 0
        : (math.sin(2 * math.pi * 440 * i / _rate) * amp * 32767).round();
    bd.setInt16(i * 2, v, Endian.little);
  }
  return out;
}

Uint8List _concat(List<Uint8List> parts) {
  final bb = BytesBuilder(copy: false);
  for (final p in parts) {
    bb.add(p);
  }
  return bb.toBytes();
}

void main() {
  group('VoiceActivityDetector', () {
    test('segments one utterance from silence-speech-silence', () {
      final vad = VoiceActivityDetector();
      final audio = _concat([
        _pcm(500),
        _pcm(800, amp: 0.3),
        _pcm(1000),
      ]);

      final utterances = vad.add(audio);
      expect(utterances, hasLength(1));
      expect(vad.isSpeaking, isFalse);

      // The captured utterance actually contains the loud part.
      expect(pcm16Rms(utterances.single), greaterThan(0.05));
      // Roughly pre-roll + speech + hangover, not the whole buffer.
      final ms = utterances.single.length / 2 / _rate * 1000;
      expect(ms, greaterThan(800));
      expect(ms, lessThan(2200));
    });

    test('pure silence yields nothing', () {
      final vad = VoiceActivityDetector();
      expect(vad.add(_pcm(3000)), isEmpty);
      expect(vad.flush(), isNull);
    });

    test('a blip shorter than minUtterance is dropped', () {
      final vad = VoiceActivityDetector();
      final out = vad.add(_concat([
        _pcm(300),
        _pcm(120, amp: 0.3),
        _pcm(1000),
      ]));
      expect(out, isEmpty);
    });

    test('flush emits an utterance still in progress', () {
      final vad = VoiceActivityDetector();
      vad.add(_concat([_pcm(200), _pcm(900, amp: 0.3)]));
      expect(vad.isSpeaking, isTrue);
      final tail = vad.flush();
      expect(tail, isNotNull);
      expect(vad.isSpeaking, isFalse);
    });

    test('steady low background noise never opens an utterance', () {
      final vad = VoiceActivityDetector();
      // ~0.004 RMS hiss, above the raw floor but the adaptive gate outruns it.
      expect(vad.add(_pcm(4000, amp: 0.006)), isEmpty);
      expect(vad.isSpeaking, isFalse);
    });

    test('a one-frame transient in noise is debounced away', () {
      final vad = VoiceActivityDetector();
      final out = vad.add(_concat([
        _pcm(2000, amp: 0.006),
        _pcm(30, amp: 0.6), // single loud click
        _pcm(2000, amp: 0.006),
      ]));
      expect(out, isEmpty);
    });

    test('still segments speech that sits on top of background noise', () {
      final vad = VoiceActivityDetector();
      final out = vad.add(_concat([
        _pcm(600, amp: 0.006),
        _pcm(900, amp: 0.3),
        _pcm(1200, amp: 0.006),
      ]));
      expect(out, hasLength(1));
      expect(pcm16Rms(out.single), greaterThan(0.05));
    });

    test('handles arbitrary chunk boundaries', () {
      final vad = VoiceActivityDetector();
      final audio = _concat([_pcm(400), _pcm(700, amp: 0.3), _pcm(1000)]);
      final results = <int>[];
      // feed in irregular 777-byte slices
      for (var i = 0; i < audio.length; i += 777) {
        final end = math.min(i + 777, audio.length);
        results.addAll(
          vad.add(Uint8List.sublistView(audio, i, end)).map((u) => u.length),
        );
      }
      expect(results, hasLength(1));
    });
  });
}
