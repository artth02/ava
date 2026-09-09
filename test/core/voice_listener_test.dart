import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/voice_listener.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _tone(int ms, {double amp = 0.0}) {
  final n = 16000 * ms ~/ 1000;
  final out = Uint8List(n * 2);
  final bd = ByteData.sublistView(out);
  for (var i = 0; i < n; i++) {
    final v = amp == 0
        ? 0
        : (math.sin(2 * math.pi * 300 * i / 16000) * amp * 32767).round();
    bd.setInt16(i * 2, v, Endian.little);
  }
  return out;
}

/// Emits one self-contained utterance (silence → speech → trailing silence so
/// the VAD closes it).
void _utter(FakeMicrophoneService mic) {
  mic
    ..emit(_tone(300))
    ..emit(_tone(700, amp: 0.3))
    ..emit(_tone(900));
}

void main() {
  test('a stale / backlogged queue is trimmed, not transcribed', () async {
    final mic = FakeMicrophoneService();
    final log = ConsoleLog();
    final stt = FakeSpeechTranscriber(
      fallback: 'cmd',
      transcribeDelay: const Duration(milliseconds: 120),
    );
    final listener = VoiceListener(
      mic: mic,
      transcriber: stt,
      log: log,
      maxPendingDepth: 2,
    );
    addTearDown(listener.dispose);
    await listener.start();

    for (var i = 0; i < 6; i++) {
      _utter(mic);
    }
    await Future<void>.delayed(const Duration(milliseconds: 700));

    // 6 utterances segmented, but the queue is capped — far fewer reach STT.
    expect(stt.calls.length, lessThan(6));
    expect(
      log.history.where((e) => e.message.contains('backlogged')),
      isNotEmpty,
    );
  });

  test('discardPending drops queued and in-flight utterances', () async {
    final mic = FakeMicrophoneService();
    final stt = FakeSpeechTranscriber(
      fallback: 'cmd',
      transcribeDelay: const Duration(milliseconds: 100),
    );
    final listener = VoiceListener(mic: mic, transcriber: stt);
    addTearDown(listener.dispose);

    final transcripts = <String>[];
    listener.events.listen((e) {
      if (e is VoiceTranscript) transcripts.add(e.text);
    });

    await listener.start();
    _utter(mic);
    _utter(mic);
    _utter(mic);
    await Future<void>.delayed(const Duration(milliseconds: 30)); // #1 mid-decode
    listener.discardPending();
    await Future<void>.delayed(const Duration(milliseconds: 400));

    expect(transcripts, isEmpty);
  });

  test('two quick commands both reach the transcriber, in order', () async {
    final mic = FakeMicrophoneService();
    final stt = FakeSpeechTranscriber(scripted: ['gear up', 'lights on']);
    final listener = VoiceListener(mic: mic, transcriber: stt);
    addTearDown(listener.dispose);

    final transcripts = <String>[];
    listener.events.listen((e) {
      if (e is VoiceTranscript) transcripts.add(e.text);
    });

    await listener.start();
    _utter(mic);
    _utter(mic);
    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(transcripts, ['gear up', 'lights on']);
  });

  test('mic audio -> VAD -> transcriber -> VoiceTranscript event', () async {
    final mic = FakeMicrophoneService();
    final stt = FakeSpeechTranscriber(scripted: ['raise the landing gear']);
    final listener = VoiceListener(mic: mic, transcriber: stt);
    addTearDown(listener.dispose);

    final transcripts = <String>[];
    final phases = <VoiceListenerPhase>[];
    listener.events.listen((e) {
      if (e is VoiceTranscript) transcripts.add(e.text);
      if (e is VoicePhaseChanged) phases.add(e.phase);
    });

    await listener.start(deviceId: 'mic-usb-01');
    expect(mic.lastDeviceId, 'mic-usb-01');

    mic.emit(_tone(400)); // silence
    mic.emit(_tone(700, amp: 0.3)); // speech
    mic.emit(_tone(1000)); // trailing silence -> utterance closes
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(transcripts, ['raise the landing gear']);
    expect(stt.calls, hasLength(1));
    expect(phases, contains(VoiceListenerPhase.hearing));
    expect(phases, contains(VoiceListenerPhase.transcribing));
  });

  test('empty transcript is not emitted as a command', () async {
    final listener = VoiceListener(
      mic: FakeMicrophoneService(),
      transcriber: FakeSpeechTranscriber(scripted: ['   ']),
    );
    addTearDown(listener.dispose);

    final transcripts = <String>[];
    listener.events.listen((e) {
      if (e is VoiceTranscript) transcripts.add(e.text);
    });

    await listener.start();
    (listener.mic as FakeMicrophoneService)
      ..emit(_tone(300))
      ..emit(_tone(700, amp: 0.3))
      ..emit(_tone(1000));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(transcripts, isEmpty);
  });

  test('levels stream reports per-chunk RMS and drops to 0 on stop', () async {
    final mic = FakeMicrophoneService();
    final listener = VoiceListener(
      mic: mic,
      transcriber: FakeSpeechTranscriber(fallback: 'x'),
    );
    addTearDown(listener.dispose);

    final levels = <double>[];
    listener.levels.listen(levels.add);

    await listener.start();
    mic.emit(_tone(60, amp: 0.5));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(levels.last, greaterThan(0.1));

    await listener.stop();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(levels.last, 0);
  });

  test('an unexpected stream drop is auto-restarted', () async {
    final mic = FakeMicrophoneService();
    final listener = VoiceListener(
      mic: mic,
      transcriber: FakeSpeechTranscriber(fallback: 'x'),
    );
    addTearDown(listener.dispose);

    await listener.start(deviceId: 'mic-usb-01');
    mic.endStream(); // OS drops the device
    await Future<void>.delayed(const Duration(milliseconds: 700));

    expect(listener.isRunning, isTrue);
    expect(mic.isStreaming, isTrue);
    expect(mic.lastDeviceId, 'mic-usb-01'); // reopened on the same device

    // and it still works after the restart
    final transcripts = <String>[];
    listener.events.listen((e) {
      if (e is VoiceTranscript) transcripts.add(e.text);
    });
    mic
      ..emit(_tone(300))
      ..emit(_tone(700, amp: 0.3))
      ..emit(_tone(1000));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(transcripts, ['x']);
  });

  test('gives up after repeated drops', () async {
    final mic = FakeMicrophoneService();
    final listener = VoiceListener(
      mic: mic,
      transcriber: FakeSpeechTranscriber(fallback: 'x'),
    );
    addTearDown(listener.dispose);

    final phases = <VoiceListenerPhase>[];
    listener.events.listen((e) {
      if (e is VoicePhaseChanged) phases.add(e.phase);
    });

    await listener.start();
    for (var i = 0; i < 5; i++) {
      mic.endStream();
      await Future<void>.delayed(const Duration(milliseconds: 650));
    }

    expect(listener.isRunning, isFalse);
    expect(phases.last, VoiceListenerPhase.stopped);
  });

  test('muted audio never becomes a transcript', () async {
    final mic = FakeMicrophoneService();
    final stt = FakeSpeechTranscriber(fallback: 'echo of ava');
    final listener = VoiceListener(mic: mic, transcriber: stt);
    addTearDown(listener.dispose);

    final transcripts = <String>[];
    listener.events.listen((e) {
      if (e is VoiceTranscript) transcripts.add(e.text);
    });

    await listener.start();
    listener.mute();
    mic
      ..emit(_tone(300))
      ..emit(_tone(700, amp: 0.3))
      ..emit(_tone(1000));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(transcripts, isEmpty);
    expect(stt.calls, isEmpty); // not even sent to the transcriber

    listener.unmute();
    mic
      ..emit(_tone(300))
      ..emit(_tone(700, amp: 0.3))
      ..emit(_tone(1000));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(transcripts, ['echo of ava']);
  });

  test('stop() releases the mic and flushes', () async {
    final mic = FakeMicrophoneService();
    final listener = VoiceListener(
      mic: mic,
      transcriber: FakeSpeechTranscriber(fallback: 'x'),
    );
    addTearDown(listener.dispose);

    await listener.start();
    expect(mic.isStreaming, isTrue);
    await listener.stop();
    expect(mic.isStreaming, isFalse);
    expect(listener.isRunning, isFalse);
  });

  test('overlapping start()/stop() calls serialize, no phantom drops', () async {
    final mic = FakeMicrophoneService();
    final log = ConsoleLog();
    final listener = VoiceListener(
      mic: mic,
      transcriber: FakeSpeechTranscriber(fallback: 'x'),
      log: log,
    );
    addTearDown(listener.dispose);

    // fire a burst without awaiting — mimics the pipeline key churning as
    // permission / device / ready settle
    final futures = [
      listener.start(deviceId: 'mic-usb-01'),
      listener.stop(),
      listener.start(deviceId: 'mic-array-01'),
      listener.start(deviceId: 'mic-array-01'),
    ];
    await Future.wait(futures);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(listener.isRunning, isTrue);
    expect(mic.isStreaming, isTrue);
    expect(mic.lastDeviceId, 'mic-array-01');
    expect(
      log.history.where((e) => e.message.contains('keeps dropping')),
      isEmpty,
    );
    expect(
      log.history.where((e) => e.message.contains('restarting capture')),
      isEmpty,
    );

    // and it still transcribes
    final transcripts = <String>[];
    listener.events.listen((e) {
      if (e is VoiceTranscript) transcripts.add(e.text);
    });
    mic
      ..emit(_tone(300))
      ..emit(_tone(700, amp: 0.3))
      ..emit(_tone(1000));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(transcripts, ['x']);
  });

  test('pauseForPlayback closes capture; resume reopens it', () async {
    final mic = FakeMicrophoneService();
    final stt = FakeSpeechTranscriber(fallback: 'heard');
    final log = ConsoleLog();
    final listener = VoiceListener(mic: mic, transcriber: stt, log: log);
    addTearDown(listener.dispose);

    final transcripts = <String>[];
    listener.events.listen((e) {
      if (e is VoiceTranscript) transcripts.add(e.text);
    });

    await listener.start();
    await listener.pauseForPlayback();
    expect(listener.isRunning, isTrue);
    expect(mic.isStreaming, isFalse); // capture actually closed

    await listener.resumeAfterPlayback();
    expect(mic.isStreaming, isTrue);
    expect(
      log.history.where((e) => e.message.contains('keeps dropping')),
      isEmpty,
    );

    mic
      ..emit(_tone(300))
      ..emit(_tone(700, amp: 0.3))
      ..emit(_tone(1000));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(transcripts, ['heard']);
  });

  test('a superseded stream closing does not count as a drop', () async {
    final mic = FakeMicrophoneService();
    final log = ConsoleLog();
    final listener = VoiceListener(
      mic: mic,
      transcriber: FakeSpeechTranscriber(fallback: 'x'),
      log: log,
    );
    addTearDown(listener.dispose);

    await listener.start(deviceId: 'mic-usb-01');
    // switching device internally closes the old `record` stream; that old
    // stream's onDone must be ignored
    await listener.start(deviceId: 'mic-array-01');
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(
      log.history.where((e) => e.message.contains('restarting capture')),
      isEmpty,
    );
    expect(listener.isRunning, isTrue);
    expect(mic.isStreaming, isTrue);
  });
}
