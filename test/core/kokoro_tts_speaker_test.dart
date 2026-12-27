import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/core/audio/kokoro_speakers.dart';
import 'package:ava/core/audio/kokoro_synth.dart';
import 'package:ava/core/audio/kokoro_tts_speaker.dart';
import 'package:ava/core/audio/pitch_shift.dart';
import 'package:ava/core/audio/speech_segments.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/domain/tts_voice_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _Call {
  _Call(this.text, this.sid, this.speed);
  final String text;
  final int sid;
  final double speed;
}

class _FakeSynth implements KokoroSynth {
  final calls = <_Call>[];
  bool fails = false;
  bool disposed = false;
  SynthAudio audio =
      SynthAudio(Float32List.fromList([0, 0.5, -0.5, 0.25]), 24000);

  @override
  Future<SynthAudio> synthesize(String text,
      {required int sid, required double speed}) async {
    calls.add(_Call(text, sid, speed));
    if (fails) throw StateError('worker died');
    return audio;
  }

  @override
  Future<void> dispose() async => disposed = true;
}

/// Calls [onSynth] after each synthesis, before handing the audio back.
class _StopAfterFirst extends _FakeSynth {
  _StopAfterFirst(this.onSynth);
  final void Function() onSynth;

  @override
  Future<SynthAudio> synthesize(String text,
      {required int sid, required double speed}) async {
    final audio = await super.synthesize(text, sid: sid, speed: speed);
    onSynth();
    return audio;
  }
}

void main() {
  late Directory dir;
  late ConsoleLog log;
  late _FakeSynth synth;
  late List<({Uint8List wav, double volume})> played;
  var loads = 0;
  late List<KokoroAccent> accents;

  void installModel() {
    for (final f in ['model.onnx', 'voices.bin', 'tokens.txt']) {
      File(p.join(dir.path, f)).writeAsStringSync('x');
    }
    Directory(p.join(dir.path, 'espeak-ng-data')).createSync();
  }

  KokoroTtsSpeaker speaker({KokoroSynthFactory? factory}) =>
      KokoroTtsSpeaker(
        modelDir: () async => dir.path,
        log: log,
        synthFactory: factory ??
            (files, accent) async {
              accents.add(accent);
              loads++;
              return synth;
            },
        playback: (wav, volume) async => played.add((wav: wav, volume: volume)),
      );

  bool warned(String fragment) => log.history
      .any((e) => e.message.contains(fragment));

  setUp(() {
    dir = Directory.systemTemp.createTempSync('ava_kokoro_');
    addTearDown(() => dir.deleteSync(recursive: true));
    log = ConsoleLog();
    synth = _FakeSynth();
    played = [];
    loads = 0;
    accents = [];
  });

  group('the model folder', () {
    test('is found once every required file is there', () {
      expect(KokoroModelFiles.locate(dir.path), isNull);
      installModel();
      final files = KokoroModelFiles.locate(dir.path)!;
      expect(p.basename(files.model), 'model.onnx');
      expect(p.basename(files.dataDir), 'espeak-ng-data');
      expect(files.lexiconFor(KokoroAccent.us), '',
          reason: 'a pack without dictionaries falls back to espeak-ng');
    });

    test('is not found while any required piece is missing', () {
      installModel();
      for (final missing in ['model.onnx', 'voices.bin', 'tokens.txt']) {
        final f = File(p.join(dir.path, missing));
        final keep = f.readAsStringSync();
        f.deleteSync();
        expect(KokoroModelFiles.locate(dir.path), isNull, reason: missing);
        f.writeAsStringSync(keep);
      }
      Directory(p.join(dir.path, 'espeak-ng-data')).deleteSync();
      expect(KokoroModelFiles.locate(dir.path), isNull);
    });

    test('hands out exactly one accent\'s dictionary, never both', () {
      installModel();
      File(p.join(dir.path, 'lexicon-us-en.txt')).writeAsStringSync('x');
      File(p.join(dir.path, 'lexicon-gb-en.txt')).writeAsStringSync('x');
      File(p.join(dir.path, 'lexicon-zh.txt')).writeAsStringSync('x');

      final files = KokoroModelFiles.locate(dir.path)!;
      // Loading both makes the first win for every word — American voices
      // would speak with British phonemes — and prints a warning per word.
      expect(p.basename(files.lexiconFor(KokoroAccent.us)), 'lexicon-us-en.txt');
      expect(p.basename(files.lexiconFor(KokoroAccent.gb)), 'lexicon-gb-en.txt');
      expect(files.lexiconFor(KokoroAccent.gb), isNot(contains('zh')));
    });
  });

  group('availability and voices', () {
    test('unavailable until the model is installed, then available', () async {
      final s = speaker();
      expect(await s.isAvailable(), isFalse);
      installModel();
      expect(await s.isAvailable(), isTrue);
    });

    test('offers the British and the American voices for English', () async {
      final s = speaker();
      final gb = (await s.voicesFor('en-GB')).map((v) => v.id);
      final us = (await s.voicesFor('en-US')).map((v) => v.id);
      expect(gb, unorderedEquals(us));
      expect(gb, containsAll(['bf_emma', 'bm_george', 'af_heart']));
      expect(await s.voicesFor('fr-FR'), isEmpty);
    });
  });

  group('speaking', () {
    test('renders the reply with the voice\'s speaker id and plays it', () async {
      installModel();
      final s = speaker();
      await s.speak('Shields forward.',
          voiceId: 'bf_emma', languageTag: 'en-GB', volume: 0.6, speed: 1.25);

      expect(synth.calls, hasLength(1));
      expect(synth.calls.single.text, 'Shields forward.');
      expect(synth.calls.single.sid, kKokoroSpeakerIds['bf_emma']);
      expect(synth.calls.single.speed, 1.25);
      expect(played, hasLength(1));
      expect(played.single.volume, 0.6);
      // A real WAV of the synthesised samples reached the player.
      final wav = played.single.wav;
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(ByteData.sublistView(wav).getUint32(24, Endian.little), 24000);
      expect(wav.length, 44 + 4 * 2);
    });

    test('speaks one sentence at a time, with a real pause between them',
        () async {
      installModel();
      await speaker().speak('Gear down. Want me to pop flares? Copy.',
          voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1, speed: 1.0);

      expect(synth.calls.map((c) => c.text),
          ['Gear down.', 'Want me to pop flares?', 'Copy.']);
      expect(played, hasLength(3), reason: 'each sentence plays once it is ready');
      // 4 samples each, then the statement's and the question's silences at
      // 24 kHz; nothing after the last sentence.
      int samples(int i) => (played[i].wav.length - 44) ~/ 2;
      expect(samples(0), 4 + (kSentencePause.inMicroseconds * 24000 / 1e6).round());
      expect(samples(1), 4 + (kQuestionPause.inMicroseconds * 24000 / 1e6).round());
      expect(samples(2), 4);
    });

    test('a ducked reply stays ducked for the sentences after it', () async {
      installModel();
      final s = speaker();
      var first = true;
      synth = _StopAfterFirst(() {
        if (first) unawaited(s.setVolume(0.2));
        first = false;
      });
      await s.speak('Gear down. Gear up.',
          voiceId: 'bf_emma', languageTag: 'en-GB', volume: 0.8);
      expect(played.map((p) => p.volume), [0.2, 0.2]);
    });

    test('onStart fires once, when the first sentence starts', () async {
      installModel();
      var starts = 0;
      await speaker().speak('One. Two. Three.',
          voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1,
          onStart: () => starts++);
      expect(starts, 1);
      expect(played, hasLength(3));
    });

    test('stopped between sentences, it plays nothing', () async {
      installModel();
      final s = speaker();
      var first = true;
      synth = _StopAfterFirst(() {
        if (first) unawaited(s.stop());
        first = false;
      });
      await s.speak('Gear down. Gear up.',
          voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);
      expect(played, isEmpty);
      expect(synth.calls, hasLength(1), reason: 'no work after the stop');
    });

    group('pitch', () {
      /// A steady tone long enough to resample (the default fake clip is 4
      /// samples, which is too short to interpolate).
      void useTone() => synth.audio = SynthAudio(
          Float32List.fromList([
            for (var i = 0; i < 2400; i++)
              0.5 * math.sin(2 * math.pi * 300 * i / 24000),
          ]),
          24000);

      int playedSamples() => (played.single.wav.length - 44) ~/ 2;

      test('no shift: the samples reach the player as synthesised', () async {
        installModel();
        useTone();
        await speaker().speak('x',
            voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1, speed: 1.0);
        expect(synth.calls.single.speed, 1.0);
        expect(playedSamples(), 2400);
      });

      test('a deeper voice is generated faster, then stretched back to the '
          'same length', () async {
        installModel();
        useTone();
        await speaker().speak('x',
            voiceId: 'af_kore',
            languageTag: 'en-US',
            volume: 1,
            speed: 1.0,
            pitch: -3);

        final ratio = pitchRatio(-3);
        expect(synth.calls.single.speed, closeTo(1 / ratio, 1e-9));
        // 2400 samples came back for a reply that, at speed 1/ratio, is shorter
        // by that ratio; the shift restores the length.
        expect(playedSamples(), (2400 / ratio).floor());
      });

      test('pitch and speed combine: the model is asked for speed / ratio',
          () async {
        installModel();
        useTone();
        await speaker().speak('x',
            voiceId: 'af_kore',
            languageTag: 'en-US',
            volume: 1,
            speed: 1.2,
            pitch: -2);
        expect(synth.calls.single.speed, closeTo(1.2 / pitchRatio(-2), 1e-9));
      });

      test('a higher voice is generated slower', () async {
        installModel();
        useTone();
        await speaker().speak('x',
            voiceId: 'af_nova',
            languageTag: 'en-US',
            volume: 1,
            pitch: 2);
        expect(synth.calls.single.speed, lessThan(1.0));
        expect(synth.calls.single.speed, closeTo(1 / pitchRatio(2), 1e-9));
      });

      test('a shift beyond the supported range is held to it', () async {
        installModel();
        useTone();
        final s = speaker();
        await s.speak('a',
            voiceId: 'af_kore', languageTag: 'en-US', volume: 1, pitch: -12);
        await s.speak('b',
            voiceId: 'af_kore', languageTag: 'en-US', volume: 1, pitch: kTtsPitchMin);
        expect(synth.calls[0].speed, closeTo(synth.calls[1].speed, 1e-9));
      });

      test('the requested pace stays inside what the model accepts', () async {
        installModel();
        useTone();
        await speaker().speak('x',
            voiceId: 'af_kore',
            languageTag: 'en-US',
            volume: 1,
            speed: kTtsSpeedMax,
            pitch: kTtsPitchMin);
        expect(synth.calls.single.speed, inInclusiveRange(0.25, 3.0));
      });
    });

    test('keeps speed and volume inside their limits', () async {
      installModel();
      final s = speaker();
      await s.speak('a',
          voiceId: 'bf_emma', languageTag: 'en-GB', volume: 3, speed: 9);
      await s.speak('b',
          voiceId: 'bf_emma', languageTag: 'en-GB', volume: -1, speed: 0.01);

      expect(synth.calls.map((c) => c.speed), [kTtsSpeedMax, kTtsSpeedMin]);
      expect(played.map((x) => x.volume), [1.0, 0.0]);
    });

    test('loads the model once, however many replies follow', () async {
      installModel();
      final s = speaker();
      for (var i = 0; i < 3; i++) {
        await s.speak('x',
            voiceId: 'bm_george', languageTag: 'en-GB', volume: 1);
      }
      expect(loads, 1);
      expect(synth.calls, hasLength(3));
    });

    test('a British voice loads the British dictionary', () async {
      installModel();
      await speaker().speak('x',
          voiceId: 'bf_lily', languageTag: 'en-GB', volume: 1);
      expect(accents, [KokoroAccent.gb]);
    });

    test('switching accent swaps the loaded model, releasing the old one first',
        () async {
      installModel();
      final made = <_FakeSynth>[];
      final s = speaker(factory: (files, accent) async {
        accents.add(accent);
        return _FakeSynth()..also(made.add);
      });

      await s.speak('a', voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);
      await s.speak('b', voiceId: 'bm_george', languageTag: 'en-GB', volume: 1);
      expect(accents, [KokoroAccent.gb], reason: 'same accent: model reused');

      await s.speak('c', voiceId: 'af_heart', languageTag: 'en-US', volume: 1);
      expect(accents, [KokoroAccent.gb, KokoroAccent.us]);
      expect(made.first.disposed, isTrue, reason: 'the old model is released');
      expect(made.last.disposed, isFalse);
      expect(made.last.calls.single.sid, kKokoroSpeakerIds['af_heart']);

      await s.speak('d', voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);
      expect(accents.last, KokoroAccent.gb, reason: 'and back again');
      expect(made, hasLength(3));
    });

    test('the accent follows the voice name: b* is British, the rest American',
        () {
      expect(kokoroAccentOf('bf_emma'), KokoroAccent.gb);
      expect(kokoroAccentOf('bm_lewis'), KokoroAccent.gb);
      expect(kokoroAccentOf('af_bella'), KokoroAccent.us);
      expect(kokoroAccentOf('am_michael'), KokoroAccent.us);
    });

    test('a voice with no speaker id says nothing (and does not load the model)',
        () async {
      installModel();
      await speaker().speak('x',
          voiceId: 'nobody', languageTag: 'en-GB', volume: 1);
      expect(loads, 0);
      expect(played, isEmpty);
      expect(warned('nobody'), isTrue);
    });

    test('without the model it stays quiet, and works once it is installed',
        () async {
      final s = speaker();
      await s.speak('x', voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);
      expect(played, isEmpty);
      expect(warned('not installed'), isTrue);

      installModel();
      await s.speak('x', voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);
      expect(played, hasLength(1));
    });

    test('a model that will not load is logged, silent, and not retried',
        () async {
      installModel();
      var attempts = 0;
      final s = speaker(factory: (files, accent) async {
        attempts++;
        throw StateError('this Kokoro pack has 11 voices');
      });
      await s.speak('x', voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);
      await s.speak('x', voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);

      expect(attempts, 1);
      expect(played, isEmpty);
      expect(warned('11 voices'), isTrue);
    });

    test('a synthesis failure is logged and nothing is played', () async {
      installModel();
      synth.fails = true;
      await speaker().speak('x',
          voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);
      expect(played, isEmpty);
      expect(warned('synth failed'), isTrue);
    });

    test('empty audio is not played', () async {
      installModel();
      synth.audio = SynthAudio(Float32List(0), 24000);
      await speaker().speak('x',
          voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);
      expect(played, isEmpty);
      expect(warned('no audio'), isTrue);
    });

    test('a player that throws does not escape', () async {
      installModel();
      final s = KokoroTtsSpeaker(
        modelDir: () async => dir.path,
        log: log,
        synthFactory: (_, _) async => synth,
        playback: (_, _) async => throw StateError('no audio device'),
      );
      await s.speak('x', voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);
      expect(warned('playback failed'), isTrue);
    });

    test('reports when the audio starts', () async {
      installModel();
      var started = 0;
      await speaker().speak('x',
          voiceId: 'bf_emma',
          languageTag: 'en-GB',
          volume: 1,
          onStart: () => started++);
      expect(started, 1);
      expect(played, hasLength(1));
    });

    test('stopped while synthesising, it plays nothing (barge-in)', () async {
      installModel();
      final s = speaker();
      var started = 0;
      final spoken = s.speak('x',
          voiceId: 'bf_emma',
          languageTag: 'en-GB',
          volume: 1,
          onStart: () => started++);
      await s.stop(); // the pilot talked before the reply was ready
      await spoken;
      expect(synth.calls, hasLength(1));
      expect(played, isEmpty);
      expect(started, 0);
    });
  });

  test('disposing releases the loaded model', () async {
    installModel();
    final s = speaker();
    await s.speak('x', voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);
    await s.dispose();
    expect(synth.disposed, isTrue);
  });

  group('the speaker-id table', () {
    test('every Kokoro voice in the catalogue has an id', () {
      for (final v in kTtsVoiceCatalog.where((v) => v.engine == TtsEngine.kokoro)) {
        expect(kKokoroSpeakerIds, contains(v.id), reason: v.id);
      }
    });

    test('ids are unique and inside the pack', () {
      final ids = kKokoroSpeakerIds.values.toList();
      expect(ids.toSet().length, ids.length);
      expect(ids.every((i) => i >= 0 && i < kKokoroSpeakerCount), isTrue);
    });

    test('British voices are the b* names, American the a* ones', () {
      for (final v in kTtsVoiceCatalog.where((v) => v.engine == TtsEngine.kokoro)) {
        final accent = v.id[0]; // a = American, b = British
        expect(v.languageTag, accent == 'b' ? 'en-GB' : 'en-US', reason: v.id);
      }
    });
  });
}

extension _Also<T> on T {
  /// Runs [f] with this value and returns it (handy in a cascade-less lambda).
  T also(void Function(T) f) {
    f(this);
    return this;
  }
}
