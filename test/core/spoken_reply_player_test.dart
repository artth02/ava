import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/audio/spoken_reply_player.dart';
import 'package:ava/core/audio/voice_listener.dart';
import 'package:ava/core/logging/console_log.dart';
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

const ReplyLine _line = (
  text: 'The Gladius is a light fighter built by Aegis Dynamics.',
  voiceId: 'af_heart',
  languageTag: 'en-US',
  volume: 1.0,
  speed: 1.0,
  pitch: 0.0,
);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late FakeMicrophoneService mic;
  late FakeSpeechTranscriber stt;
  late VoiceListener listener;
  late FakeTtsSpeaker speaker;
  late SpokenReplyPlayer player;
  late List<VoiceEvent> events;
  late List<bool> speaking;

  setUp(() async {
    mic = FakeMicrophoneService();
    stt = FakeSpeechTranscriber(fallback: 'ava stop');
    listener = VoiceListener(mic: mic, transcriber: stt, log: ConsoleLog());
    speaker = FakeTtsSpeaker(holdPlayback: true);
    player = SpokenReplyPlayer(
      listener: listener,
      tail: const Duration(milliseconds: 50),
    );
    events = [];
    speaking = [];
    listener.events.listen(events.add);
    await listener.start();
  });

  tearDown(() => listener.dispose());

  Future<ReplyPlayback> play({required bool bargeIn}) =>
      player.play(speaker, _line, bargeIn: bargeIn, onSpeaking: speaking.add);

  List<String> transcripts() => [
    for (final e in events)
      if (e is VoiceTranscript) e.text,
  ];

  test('off: capture is closed while A.V.A speaks, reopened after', () async {
    final done = play(bargeIn: false);
    await _settle();
    expect(speaker.isPlaying, isTrue);
    expect(mic.isStreaming, isFalse);
    expect(speaking, [true]);

    speaker.finishPlayback();
    expect(await done, ReplyPlayback.finished);
    expect(mic.isStreaming, isTrue);
    expect(speaking, [true, false]);
  });

  test(
    'on: A.V.A\'s own voice through a whole reply triggers nothing',
    () async {
      final done = play(bargeIn: true);
      await _settle();
      expect(mic.isStreaming, isTrue, reason: 'capture stays open');
      expect(listener.isGuardingPlayback, isTrue);

      // Six seconds of A.V.A at the mic, syllables and gaps.
      for (var i = 0; i < 30; i++) {
        mic
          ..emit(_tone(120, rms: 0.08))
          ..emit(_tone(80, rms: 0.02));
      }
      await _settle();
      speaker.finishPlayback();
      mic.emit(_tone(60, rms: 0.03)); // reverb in the tail
      expect(await done, ReplyPlayback.finished);

      expect(speaker.stopCount, 0);
      expect(events.whereType<VoiceBargeIn>(), isEmpty);
      expect(stt.calls, isEmpty, reason: 'nothing A.V.A said was transcribed');
      expect(listener.isGuardingPlayback, isFalse);
      expect(speaking.last, isFalse);

      // Back to normal listening: the pilot is heard.
      mic
        ..emit(_tone(300))
        ..emit(_tone(700, rms: 0.2))
        ..emit(_tone(900));
      await _settle();
      expect(transcripts(), ['ava stop']);
    },
  );

  test('on: talking over the reply ducks it, and words that matter stop it', () async {
    player = SpokenReplyPlayer(
      listener: listener,
      tail: const Duration(milliseconds: 50),
      interrupts: (said) => said == 'ava stop',
    );
    final done = play(bargeIn: true);
    await _settle();
    mic.emit(_tone(600, rms: 0.05)); // A.V.A, calibrating
    await _settle();
    expect(speaker.isPlaying, isTrue);

    mic.emit(_tone(200, rms: 0.3)); // the pilot, well over A.V.A
    await _settle();
    expect(speaker.volumes, [0.2], reason: 'ducked, not stopped');
    expect(speaker.isPlaying, isTrue);
    expect(events.whereType<VoiceBargeIn>(), hasLength(1));

    // The rest of what the pilot says, then silence: one utterance.
    mic
      ..emit(_tone(500, rms: 0.3))
      ..emit(_tone(900));
    expect(await done, ReplyPlayback.interrupted);
    expect(speaker.stopCount, 1);
    expect(speaker.isPlaying, isFalse);
    expect(speaking, [true, false]);
    expect(transcripts(), ['ava stop']);
    expect(stt.calls, hasLength(1));
    expect(listener.isGuardingPlayback, isFalse);
  });

  test('on: chatter over the reply brings it back to full volume, guarded again', () async {
    stt = FakeSpeechTranscriber(fallback: 'nice weather today');
    await listener.dispose();
    listener = VoiceListener(mic: mic, transcriber: stt, log: ConsoleLog());
    listener.events.listen(events.add);
    await listener.start();
    player = SpokenReplyPlayer(
      listener: listener,
      tail: const Duration(milliseconds: 50),
      interrupts: (said) => said == 'ava stop',
    );
    final done = play(bargeIn: true);
    await _settle();
    mic.emit(_tone(600, rms: 0.05));
    await _settle();
    mic
      ..emit(_tone(700, rms: 0.3))
      ..emit(_tone(900));
    await _settle();
    expect(transcripts(), ['nice weather today']);
    expect(speaker.volumes, [0.2, 1.0], reason: 'ducked, then back');
    expect(speaker.isPlaying, isTrue);
    expect(speaker.stopCount, 0);
    expect(listener.isGuardingPlayback, isTrue, reason: 'the rest of the reply is guarded');

    speaker.finishPlayback();
    expect(await done, ReplyPlayback.finished);
    expect(speaking, [true, false]);
  });

  test('on: a bang that never becomes words lets the reply carry on', () async {
    player = SpokenReplyPlayer(
      listener: listener,
      tail: const Duration(milliseconds: 50),
      interrupts: (_) => true,
      hearWindow: const Duration(milliseconds: 150),
    );
    final done = play(bargeIn: true);
    await _settle();
    mic.emit(_tone(600, rms: 0.05));
    await _settle();
    mic
      ..emit(_tone(130, rms: 0.4)) // a short knock: over the gate, too short for the VAD
      ..emit(_tone(1200)); // the mic keeps streaming: the VAD closes and drops it
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    expect(stt.calls, isEmpty);
    expect(speaker.volumes, [0.2, 1.0]);
    expect(speaker.isPlaying, isTrue);
    speaker.finishPlayback();
    expect(await done, ReplyPlayback.finished);
    expect(speaker.stopCount, 0);
  });

  test('on: sound over the reply ducks it well inside 300 ms of capture', () async {
    final done = play(bargeIn: true);
    await _settle();
    mic.emit(_tone(600, rms: 0.05));
    await _settle();
    // The pilot's voice in 10 ms capture chunks: count how much it took.
    var fed = 0;
    while (speaker.volumes.isEmpty && fed < 300) {
      mic.emit(_tone(10, rms: 0.3));
      fed += 10;
      await Future<void>.delayed(Duration.zero);
    }
    expect(speaker.volumes, [0.2]);
    expect(fed, lessThanOrEqualTo(150));
    mic
      ..emit(_tone(400, rms: 0.3))
      ..emit(_tone(900));
    expect(await done, ReplyPlayback.interrupted, reason: 'words, and no rule given: any words stop it');
  });

  test('on: room talk while the reply is synthesised does not cancel it',
      () async {
    // A speaker still synthesising: speak() waits before onStart.
    final synth = Completer<void>();
    final slow = _SlowStartSpeaker(speaker, synth.future);
    final done = player.play(slow, _line, bargeIn: true);
    await _settle();
    mic.emit(_tone(2000, rms: 0.1));
    await _settle();
    synth.complete();
    await _settle();
    expect(speaker.isPlaying, isTrue);
    speaker.finishPlayback();
    expect(await done, ReplyPlayback.finished);
    expect(speaker.stopCount, 0);
    expect(stt.calls, isEmpty);
  });

  test('on, but the listener is off: the reply plays the old way', () async {
    await listener.stop();
    final done = play(bargeIn: true);
    await _settle();
    expect(listener.isGuardingPlayback, isFalse);
    speaker.finishPlayback();
    expect(await done, ReplyPlayback.finished);
    expect(mic.isStreaming, isFalse);
  });

  test('on: a pilot talking in the tail is heard, not stopped', () async {
    player = SpokenReplyPlayer(
      listener: listener,
      tail: const Duration(milliseconds: 400),
    );
    final done = play(bargeIn: true);
    await _settle();
    mic.emit(_tone(600, rms: 0.05));
    await _settle();
    speaker.finishPlayback();
    await _settle();
    mic
      ..emit(_tone(400, rms: 0.3))
      ..emit(_tone(900));
    expect(await done, ReplyPlayback.finished);
    await _settle();
    expect(speaker.stopCount, 0);
    expect(transcripts(), ['ava stop']);
  });
}

/// Delays [inner]'s speak (and so its `onStart`) until [ready]: a speaker still
/// synthesising or downloading.
class _SlowStartSpeaker extends FakeTtsSpeaker {
  _SlowStartSpeaker(this.inner, this.ready);

  final FakeTtsSpeaker inner;
  final Future<void> ready;
  bool _stopped = false;

  @override
  Future<void> speak(
    String text, {
    required String voiceId,
    required String languageTag,
    required double volume,
    double speed = 1.0,
    double pitch = 0.0,
    void Function()? onStart,
  }) async {
    await ready;
    if (_stopped) return;
    await inner.speak(
      text,
      voiceId: voiceId,
      languageTag: languageTag,
      volume: volume,
      onStart: onStart,
    );
  }

  @override
  Future<void> stop() async {
    _stopped = true;
    await inner.stop();
  }
}
