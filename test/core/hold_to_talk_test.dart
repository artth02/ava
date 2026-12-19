import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/audio/hold_capture.dart';
import 'package:ava/core/audio/spoken_reply_player.dart';
import 'package:ava/core/audio/voice_listener.dart';
import 'package:ava/core/platform/global_hotkey_hook_windows.dart';
import 'package:ava/core/platform/hold_key.dart';
import 'package:ava/core/platform/key_poller.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _pcm(int ms, {double amp = 0}) {
  final n = 16 * ms;
  final out = Uint8List(n * 2);
  final bd = ByteData.sublistView(out);
  for (var i = 0; i < n; i++) {
    bd.setInt16(i * 2, (math.sin(2 * math.pi * 300 * i / 16000) * amp * 32767).round(),
        Endian.little);
  }
  return out;
}

int _ms(Uint8List pcm) => pcm.length ~/ 32;

Future<void> _wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  group('HoldKey', () {
    test('survives being saved, its label included', () {
      for (final k in [
        HoldKey.period,
        HoldKey(token: 'backslash', label: '|'),
        HoldKey(token: 'mouse4', label: 'Mouse 4'),
      ]) {
        expect(HoldKey.parse(k.stored), k);
      }
    });

    test('refuses a key it does not know', () {
      expect(() => HoldKey(token: 'joy1', label: 'Joy 1'), throwsFormatException);
      expect(() => HoldKey(token: 'n', label: ' '), throwsFormatException);
      expect(() => HoldKey.parse('period'), throwsFormatException);
    });

    test('mouse buttons and function keys are never typing', () {
      expect(HoldKey.period.isForTyping, isTrue);
      expect(HoldKey(token: 'f', label: 'F').isForTyping, isTrue);
      expect(HoldKey(token: 'f9', label: 'F9').isForTyping, isFalse);
      expect(HoldKey(token: 'mouse4', label: 'Mouse 4').isForTyping, isFalse);
    });
  });

  group('KeyPoller', () {
    late KeyPoller poller;
    late List<bool> seen;
    var down = false;

    setUp(() {
      down = false;
      seen = [];
      poller = KeyPoller(interval: const Duration(milliseconds: 2));
      poller.changes.listen(seen.add);
    });
    tearDown(() => poller.dispose());

    test('reports each press and release once', () async {
      poller.start(() => down);
      await _wait(10);
      expect(seen, isEmpty);
      down = true;
      await _wait(20);
      down = false;
      await _wait(20);
      expect(seen, [true, false]);
    });

    test('a key already down counts only from its next press', () async {
      down = true;
      poller.start(() => down);
      await _wait(20);
      down = false;
      await _wait(20);
      expect(seen, isEmpty);
      down = true;
      await _wait(20);
      expect(seen, [true]);
    });

    test('stopping while held releases it', () async {
      poller.start(() => down);
      down = true;
      await _wait(20);
      poller.stop();
      expect(seen, [true, false]);
    });
  });

  test('Windows finds the virtual key of every kind of key', () {
    int vk(String token) =>
        WindowsGlobalHotkeyHook.virtualKeyOf(HoldKey(token: token, label: 'x'));
    expect(vk('f9'), 0x78);
    expect(vk('space'), 0x20);
    expect(vk('lctrl'), 0xA2);
    expect(vk('rctrl'), 0xA3, reason: 'the right one, not just any Ctrl');
    expect(vk('ralt'), 0xA5);
    expect(vk('home'), 0x24);
    expect(vk('np_7'), 0x67, reason: 'not Home, whose scancode it shares');
    expect(vk('mouse4'), 0x05);
    expect(vk('mouse5'), 0x06);
    expect(vk('period'), isNonZero);
  }, skip: !Platform.isWindows);

  group('HoldCapture', () {
    test('keeps the moment before the press and all of the hold', () {
      final c = HoldCapture();
      for (var i = 0; i < 50; i++) {
        c.add(_pcm(20, amp: 0.2)); // a second of chatter nobody asked for
      }
      c.press();
      c.add(_pcm(1000, amp: 0.2));
      expect(_ms(c.release()!), inInclusiveRange(1240, 1260));
    });

    test('without the moment before when that was A.V.A talking', () {
      final c = HoldCapture()
        ..add(_pcm(200, amp: 0.2))
        ..press(keepPreRoll: false)
        ..add(_pcm(500, amp: 0.2));
      expect(_ms(c.release()!), 500);
    });

    test('a silent hold is nothing said', () {
      final c = HoldCapture()
        ..press()
        ..add(_pcm(1500));
      expect(c.release(), isNull);
    });

    test('a short word is enough', () {
      final c = HoldCapture()
        ..press()
        ..add(_pcm(400))
        ..add(_pcm(240, amp: 0.05));
      expect(c.release(), isNotNull);
    });

    test('a key left down stops filling memory', () {
      final c = HoldCapture(maxHold: const Duration(seconds: 1))..press();
      for (var i = 0; i < 50; i++) {
        c.add(_pcm(100, amp: 0.2));
      }
      expect(_ms(c.release()!), 1000);
    });
  });

  group('VoiceListener with the talk key', () {
    late FakeMicrophoneService mic;
    late FakeSpeechTranscriber stt;
    late VoiceListener listener;
    late List<VoiceEvent> events;

    setUp(() async {
      mic = FakeMicrophoneService();
      stt = FakeSpeechTranscriber(fallback: 'landing gear');
      listener = VoiceListener(mic: mic, transcriber: stt, holdToTalk: true);
      events = [];
      listener.events.listen(events.add);
      await listener.start();
    });
    tearDown(() => listener.dispose());

    List<VoiceTranscript> heard() => events.whereType<VoiceTranscript>().toList();

    test('nothing is heard unless the key is held', () async {
      mic
        ..emit(_pcm(700, amp: 0.3))
        ..emit(_pcm(1200));
      await _wait(50);
      expect(stt.calls, isEmpty);
    });

    test('what was said in the hold is transcribed on release', () async {
      listener.holdStarted();
      mic.emit(_pcm(700, amp: 0.3));
      await _wait(10);
      expect(stt.calls, isEmpty, reason: 'still holding');
      listener.holdEnded();
      await _wait(VoiceListener.kHoldTail.inMilliseconds + 50);
      expect(heard().single.text, 'landing gear');
      expect(heard().single.held, isTrue);
    });

    test('a pause while holding does not split it', () async {
      listener.holdStarted();
      mic
        ..emit(_pcm(500, amp: 0.3))
        ..emit(_pcm(2000))
        ..emit(_pcm(500, amp: 0.3));
      listener.holdEnded();
      await _wait(VoiceListener.kHoldTail.inMilliseconds + 50);
      expect(stt.calls, hasLength(1));
    });

    test('pressed again at once, it is one utterance', () async {
      listener.holdStarted();
      mic.emit(_pcm(500, amp: 0.3));
      listener.holdEnded();
      await _wait(50);
      listener.holdStarted();
      mic.emit(_pcm(500, amp: 0.3));
      listener.holdEnded();
      await _wait(VoiceListener.kHoldTail.inMilliseconds + 50);
      expect(stt.calls, hasLength(1));
    });

    test('a hold with nothing said goes back to waiting', () async {
      listener.holdStarted();
      mic.emit(_pcm(700));
      listener.holdEnded();
      await _wait(VoiceListener.kHoldTail.inMilliseconds + 50);
      expect(stt.calls, isEmpty);
      expect((events.last as VoicePhaseChanged).phase, VoiceListenerPhase.listening);
    });

    test('the level moves only while holding', () async {
      final levels = <double>[];
      listener.levels.listen(levels.add);
      mic.emit(_pcm(200, amp: 0.3));
      await _wait(10);
      expect(levels.where((l) => l > 0), isEmpty);
      listener.holdStarted();
      mic.emit(_pcm(200, amp: 0.3));
      await _wait(10);
      expect(levels.where((l) => l > 0), isNotEmpty);
    });

    test('an always-on listener ignores the key', () async {
      final other = VoiceListener(mic: FakeMicrophoneService(), transcriber: stt);
      addTearDown(other.dispose);
      await other.start();
      other.holdStarted();
      expect(other.isHeld, isFalse);
    });

    group('and a reply', () {
      late FakeTtsSpeaker speaker;
      setUp(() => speaker = FakeTtsSpeaker(holdPlayback: true));

      Future<ReplyPlayback> play() => SpokenReplyPlayer(listener: listener).play(
            speaker,
            (text: 'Hi.', voiceId: 'v', languageTag: 'en-US', volume: 1, speed: 1, pitch: 0),
            bargeIn: false,
          );

      test('the key cuts it off, and A.V.A never hears itself', () async {
        final done = play();
        await _wait(10);
        expect(mic.isStreaming, isTrue);
        mic.emit(_pcm(400, amp: 0.3)); // A.V.A's voice
        await _wait(10);
        listener.holdStarted();
        expect(await done, ReplyPlayback.interrupted);
        expect(speaker.stopCount, 1);
        mic.emit(_pcm(600, amp: 0.3));
        listener.holdEnded();
        await _wait(VoiceListener.kHoldTail.inMilliseconds + 50);
        expect(stt.calls.single.bytes ~/ 32, 600);
      });

      test('left alone, it plays to the end', () async {
        final done = play();
        await _wait(10);
        speaker.finishPlayback();
        expect(await done, ReplyPlayback.finished);
        expect(speaker.stopCount, 0);
      });

      test('it does not start over a pilot already talking', () async {
        listener.holdStarted();
        expect(await play(), ReplyPlayback.interrupted);
        expect(speaker.spoken, isEmpty);
      });
    });
  });
}
