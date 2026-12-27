import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ava/core/audio/engine_tts_speaker.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/audio/qwen_files.dart';
import 'package:ava/core/audio/qwen_server_manager.dart';
import 'package:ava/core/audio/qwen_tts_speaker.dart';
import 'package:ava/core/audio/tts_capability_service.dart';
import 'package:ava/core/audio/wav_decoder.dart';
import 'package:ava/core/audio/wav_encoder.dart';
import 'package:ava/core/setup/artifact_manifest.dart';
import 'package:ava/core/setup/dependency.dart';
import 'package:ava/core/setup/dependency_probe.dart';
import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/domain/tts_voice_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _FakeProcess implements Process {
  final _exit = Completer<int>();
  bool killed = false;

  @override
  int get pid => 4343;
  @override
  Stream<List<int>> get stdout => const Stream.empty();
  @override
  Stream<List<int>> get stderr => const Stream.empty();
  @override
  IOSink get stdin => throw UnimplementedError();
  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    killed = true;
    if (!_exit.isCompleted) _exit.complete(0);
    return true;
  }

  @override
  Future<int> get exitCode => _exit.future;
}

const _files = QwenFiles(server: 'tts-server.exe', talker: 'talker.gguf', codec: 'codec.gguf');

/// A one-second 440 Hz tone as the server would send it.
Uint8List _tone([int ms = 400]) {
  final n = 24 * ms;
  final s = Float32List(n);
  for (var i = 0; i < n; i++) {
    s[i] = 0.3 * (i % 55 < 27 ? 1 : -1);
  }
  return encodeWav16(s, 24000);
}

class _Rig {
  _Rig({QwenFiles? files = _files, bool registerFails = false}) {
    manager = QwenServerManager(
      files: () async => files,
      reference: () async => QwenReference(name: 'thursday', wav: Uint8List.fromList([1, 2, 3]), text: 'Hello there.'),
      startupTimeout: const Duration(milliseconds: 300),
      starter: (exe, args) async {
        started.add([exe, ...args]);
        return process = _FakeProcess();
      },
      probe: (uri) async => true,
      post: (uri, body, timeout) async {
        posts.add((uri, jsonDecode(body) as Map<String, dynamic>));
        if (uri.path.endsWith('/voices') && registerFails) throw const HttpException('no');
        return _tone();
      },
    );
  }

  late final QwenServerManager manager;
  final started = <List<String>>[];
  final posts = <(Uri, Map<String, dynamic>)>[];
  _FakeProcess? process;
}

void main() {
  group('decodeWav16', () {
    test('reads what encodeWav16 wrote', () {
      final src = Float32List.fromList([0, 0.5, -0.5, 0.25]);
      final out = decodeWav16(encodeWav16(src, 24000));
      expect(out.sampleRate, 24000);
      expect(out.samples.length, 4);
      expect(out.samples[1], closeTo(0.5, 1e-3));
      expect(out.samples[2], closeTo(-0.5, 1e-3));
    });

    test('walks past an extra chunk and refuses what is not 16-bit PCM', () {
      final wav = encodeWav16(Float32List.fromList([0.1, 0.2]), 16000);
      final extra = BytesBuilder()
        ..add(wav.sublist(0, 36))
        ..add([0x4c, 0x49, 0x53, 0x54, 4, 0, 0, 0, 1, 2, 3, 4])
        ..add(wav.sublist(36));
      expect(decodeWav16(extra.toBytes()).samples.length, 2);
      expect(() => decodeWav16(Uint8List.fromList(List.filled(64, 7))), throwsFormatException);
    });
  });

  group('QwenFiles', () {
    late Directory root;
    setUp(() {
      root = Directory.systemTemp.createTempSync('ava_qwen_');
      addTearDown(() => root.deleteSync(recursive: true));
    });
    void touch(String rel) => File(p.join(root.path, rel)).createSync(recursive: true);

    test('needs the program and both models', () {
      expect(QwenFiles.locate(root.path), isNull);
      touch('bin/qwen/$kQwenServerExe');
      touch('qwen/$kQwenTalkerFile');
      expect(QwenFiles.locate(root.path), isNull, reason: 'codec missing');
      touch('qwen/$kQwenCodecFile');
      expect(QwenFiles.locate(root.path), isNotNull);
    });

    test('the probe answers per piece, and the voice also brings the program', () async {
      final probe = DiskDependencyProbe(appSupportDir: () async => root.path);
      touch('qwen/$kQwenTalkerFile');
      touch('qwen/$kQwenCodecFile');
      expect(await probe.isInstalled(DependencyId.qwenVoice), isTrue);
      expect(await probe.isInstalled(DependencyId.qwenEngine), isFalse);
      expect(await missingFor(DependencyId.qwenVoice, probe, os: TargetOs.windows),
          [DependencyId.qwenEngine]);
      touch('bin/qwen/$kQwenServerExe');
      expect(await missingFor(DependencyId.qwenVoice, probe, os: TargetOs.windows), isEmpty);
    });
  });

  group('QwenServerManager', () {
    test('starts the server with both models, then registers the cloned voice', () async {
      final rig = _Rig();
      expect(await rig.manager.ensureRunning(), QwenServerStatus.ready);
      expect(rig.started.single, containsAllInOrder(['--model', 'talker.gguf', '--codec', 'codec.gguf']));
      expect(rig.started.single, containsAllInOrder(['--host', '127.0.0.1']));
      final (uri, body) = rig.posts.single;
      expect(uri.path, '/v1/audio/voices');
      expect(body['name'], 'thursday');
      expect(body['ref_text'], 'Hello there.');
      expect(base64Decode(body['wav_b64'] as String), [1, 2, 3]);
      expect(rig.manager.voiceName, 'thursday');
    });

    test('a second call joins the first: one process, one registration', () async {
      final rig = _Rig();
      await Future.wait([rig.manager.ensureRunning(), rig.manager.ensureRunning()]);
      await rig.manager.ensureRunning();
      expect(rig.started, hasLength(1));
      expect(rig.posts, hasLength(1));
    });

    test('missing files: unavailable, nothing spawned', () async {
      final rig = _Rig(files: null);
      expect(await rig.manager.ensureRunning(), QwenServerStatus.unavailable);
      expect(rig.started, isEmpty);
    });

    test('a voice the server refuses: unavailable, and the process is killed', () async {
      final rig = _Rig(registerFails: true);
      expect(await rig.manager.ensureRunning(), QwenServerStatus.unavailable);
      expect(rig.process!.killed, isTrue);
    });

    test('synthesize sends the line, the voice and the sampling settings', () async {
      final rig = _Rig();
      await rig.manager.ensureRunning();
      await rig.manager.synthesize('Hello.', seed: 5);
      final (uri, body) = rig.posts.last;
      expect(uri.path, '/v1/audio/speech');
      expect(body, containsPair('input', 'Hello.'));
      expect(body, containsPair('voice', 'thursday'));
      expect(body, containsPair('response_format', 'wav'));
      expect(body, containsPair('seed', 5));
      expect(body, containsPair('temperature', 0.9));
    });

    test('synthesize before the server is ready fails loud', () {
      expect(() => _Rig().manager.synthesize('x'), throwsStateError);
    });

    test('dispose kills what it started', () async {
      final rig = _Rig();
      await rig.manager.ensureRunning();
      await rig.manager.dispose();
      expect(rig.process!.killed, isTrue);
      expect(rig.manager.status, QwenServerStatus.stopped);
    });
  });

  group('QwenTtsSpeaker', () {
    test('says each sentence on its own and signals the first sound once', () async {
      final rig = _Rig();
      final played = <int>[];
      final speaker = QwenTtsSpeaker(
        manager: rig.manager,
        installed: () async => true,
        playback: (wav, volume) async => played.add(wav.length),
      );
      var starts = 0;
      await speaker.speak('Gear down. Hull is fine.',
          voiceId: 'thursday', languageTag: 'en-GB', volume: 1, onStart: () => starts++);
      expect(played, hasLength(2));
      expect(starts, 1);
      final speeches = rig.posts.where((p) => p.$1.path.endsWith('/speech')).toList();
      expect(speeches.map((p) => p.$2['input']), ['Gear down.', 'Hull is fine.']);
    });

    test('the first sentence waits out its pause, the last has none', () async {
      final rig = _Rig();
      final sizes = <int>[];
      final speaker = QwenTtsSpeaker(
        manager: rig.manager,
        installed: () async => true,
        playback: (wav, volume) async => sizes.add(wav.length),
      );
      await speaker.speak('One. Two.', voiceId: 'thursday', languageTag: 'en-GB', volume: 1);
      expect(sizes[0], greaterThan(sizes[1]), reason: '480 ms of silence after the first');
    });

    test('stop before the model is up plays nothing', () async {
      final rig = _Rig();
      var played = 0;
      final speaker = QwenTtsSpeaker(
        manager: rig.manager,
        installed: () async => true,
        playback: (wav, volume) async => played++,
      );
      final done = speaker.speak('Gear down.', voiceId: 'thursday', languageTag: 'en-GB', volume: 1);
      await speaker.stop();
      await done;
      expect(played, 0);
    });

    test('a server that will not start says nothing and does not throw', () async {
      final speaker = QwenTtsSpeaker(
        manager: _Rig(files: null).manager,
        installed: () async => false,
        playback: (wav, volume) async => fail('nothing to play'),
      );
      await speaker.speak('Hi.', voiceId: 'thursday', languageTag: 'en-GB', volume: 1);
      expect(await speaker.isAvailable(), isFalse);
    });

    test('offers only the Qwen voices', () async {
      final speaker = QwenTtsSpeaker(manager: _Rig().manager, installed: () async => true);
      final voices = await speaker.voicesFor('en-US');
      expect(voices.map((v) => v.id), [kQwenThursdayVoiceId]);
    });
  });

  group('EngineTtsSpeaker', () {
    test('a line goes to the engine that owns the voice, and only one talks', () async {
      final kokoro = FakeTtsSpeaker();
      final qwen = FakeTtsSpeaker();
      final router = EngineTtsSpeaker(kokoro: kokoro, qwen: qwen);
      await router.speak('Hi.', voiceId: 'bf_emma', languageTag: 'en-GB', volume: 1);
      await router.speak('Hello.', voiceId: kQwenThursdayVoiceId, languageTag: 'en-GB', volume: 1);
      expect(kokoro.spoken.map((s) => s.text), ['Hi.']);
      expect(qwen.spoken.map((s) => s.text), ['Hello.']);
    });

    test('without the Qwen engine its voice is not offered and cannot speak', () async {
      final router = EngineTtsSpeaker(kokoro: FakeTtsSpeaker(voices: kTtsVoiceCatalog.where((v) => v.engine == TtsEngine.kokoro).toList()));
      expect((await router.voicesFor('en-GB')).any((v) => v.engine == TtsEngine.qwen), isFalse);
      expect(await router.isAvailableFor(kQwenThursdayVoiceId), isFalse);
      expect(await router.isAvailableFor('bf_emma'), isTrue);
    });

    test('availability follows the voice, through canSpeakWith', () async {
      final router = EngineTtsSpeaker(kokoro: FakeTtsSpeaker(), qwen: FakeTtsSpeaker(available: false));
      expect(await canSpeakWith(router, 'bf_emma'), isTrue);
      expect(await canSpeakWith(router, kQwenThursdayVoiceId), isFalse);
    });
  });

  group('capabilities and catalogue', () {
    test('each voice is ready by its own engine', () {
      const caps = TtsCapabilities(kokoroModel: true, qwenVoice: false);
      expect(caps.availabilityOf(voiceById('bf_emma')!), VoiceAvailability.ready);
      expect(caps.availabilityOf(voiceById(kQwenThursdayVoiceId)!), VoiceAvailability.needsModel);
      expect(const TtsCapabilities(kokoroModel: false, qwenVoice: true)
          .availabilityOf(voiceById(kQwenThursdayVoiceId)!), VoiceAvailability.ready);
    });

    test('the default voice stays a Kokoro voice, and Thursday is pinned in the manifest', () {
      expect(defaultVoice().engine, TtsEngine.kokoro);
      expect(ttsDependency(voiceById(kQwenThursdayVoiceId)!), DependencyId.qwenVoice);
      final models = kManifest[DependencyId.qwenVoice]!.artifactsFor(TargetOs.windows);
      expect(models.map((a) => a.destName), [kQwenTalkerFile, kQwenCodecFile]);
      expect(kManifest[DependencyId.qwenEngine]!.artifactsFor(TargetOs.windows).single.sha256, isNotNull);
      expect(kManifest[DependencyId.qwenVoice]!.artifactsFor(TargetOs.macos), isEmpty);
    });
  });
}
