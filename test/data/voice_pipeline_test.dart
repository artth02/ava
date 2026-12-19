import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/domain/entities/audio_input_device.dart';
import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/audio/speech_transcriber.dart';
import 'package:ava/core/audio/stt_model.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/platform/global_hotkey_hook_fake.dart';
import 'package:ava/core/platform/hold_key.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/domain/listen_mode.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pipeline_overrides.dart';

Uint8List _tone(int ms, {double amp = 0.0}) {
  final n = 16000 * ms ~/ 1000;
  final out = Uint8List(n * 2);
  final bd = ByteData.sublistView(out);
  for (var i = 0; i < n; i++) {
    bd.setInt16(
      i * 2,
      amp == 0 ? 0 : (math.sin(2 * math.pi * 300 * i / 16000) * amp * 32767).round(),
      Endian.little,
    );
  }
  return out;
}

/// A mic whose device list arrives late and that remembers where it was opened.
class _CountingMic extends FakeMicrophoneService {
  _CountingMic({required this.deviceListDelay});

  final Duration deviceListDelay;
  final startedOn = <String?>[];

  @override
  Future<List<AudioInputDevice>> listDevices() async {
    await Future<void>.delayed(deviceListDelay);
    return super.listDevices();
  }

  @override
  Future<Stream<Uint8List>> startStream({String? deviceId}) {
    startedOn.add(deviceId);
    return super.startStream(deviceId: deviceId);
  }
}

/// A mic like the real one: one shared capture, and stopping it takes a while.
/// Whatever is streaming when a stop finally lands is what gets closed.
class _SlowStopMic extends FakeMicrophoneService {
  StreamController<Uint8List>? _live;

  @override
  bool get isStreaming => _live != null;

  @override
  Future<Stream<Uint8List>> startStream({String? deviceId}) async {
    _live = StreamController<Uint8List>();
    return _live!.stream;
  }

  @override
  Future<void> stopStream() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final live = _live;
    _live = null;
    await live?.close();
  }

  @override
  Future<void> dispose() => stopStream();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> make({
    required FakeMicrophoneService mic,
    required SpeechTranscriber stt,
    required FakeInputInjector injector,
    ConsoleLog? log,
    SpeechTranscriber Function(Ref ref)? transcriber,
    // Keep the app's own transcriber/listener graph (so a model change rebuilds
    // it as it does for real) and override only what would touch the machine.
    bool realTranscriber = false,
    List<Override> extra = const [],
  }) async {
    final store = await SettingsStore.open();
    final keybinds = DefaultKeymapRepository(
      assetKey: 'assets/game/defaults/star_citizen_keybinds.json',
      fromAsset: false,
    );
    await keybinds.load();

    final c = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        consoleLogProvider.overrideWithValue(log ?? ConsoleLog()),
        microphoneServiceProvider.overrideWithValue(mic),
        if (!realTranscriber)
          transcriber == null
              ? speechTranscriberProvider.overrideWithValue(stt)
              : speechTranscriberProvider.overrideWith(transcriber),
        speechEngineBootProvider.overrideWith((ref) async {}),
        ...extra,
        inputInjectorProvider.overrideWithValue(injector),
        ttsSpeakerProvider
            .overrideWith((ref) => FakeTtsSpeaker()),
        testShipLexiconOverride,
        testFocusGuardOverride,
        runtimeProvider.overrideWith((ref) async => keybinds),
        intentParserProvider.overrideWith((ref) async => const FakeIntentParser()),
        // Lore isn't under test here, and it would otherwise touch
        // path_provider (getApplicationSupportDirectory) unmocked in this file.
        universeDbProvider.overrideWith((ref) async => null),
        textEmbedderProvider.overrideWith((ref) async => null),
        llmFilesInstalledProvider.overrideWith((ref) async => false),
      ],
    );
    addTearDown(c.dispose);
    await c.read(runtimeProvider.future);
    await c.read(intentParserProvider.future);
    await enableAllCommands(c);
    return c;
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('enabled without permission -> blockedBy permission, not running',
      () async {
    final c = await make(
      mic: FakeMicrophoneService(permission: false),
      stt: FakeSpeechTranscriber(),
      injector: FakeInputInjector(),
    );
    c.listen(voicePipelineProvider, (_, _) {}); // keep alive

    await c.read(continuousListeningProvider.notifier).set(true);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final s = c.read(voicePipelineProvider);
    expect(s.enabled, isTrue);
    expect(s.running, isFalse);
    expect(s.blockedBy, VoiceBlock.permission);
  });

  test('enabled with permission + ready engine -> speech becomes a command',
      () async {
    final mic = FakeMicrophoneService();
    final injector = FakeInputInjector();
    final c = await make(
      mic: mic,
      stt: FakeSpeechTranscriber(scripted: ['ship, raise the landing gear']),
      injector: injector,
    );
    c.listen(voicePipelineProvider, (_, _) {});

    await c.read(continuousListeningProvider.notifier).set(true);
    // let the pipeline reconcile + open the stream
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c.read(voicePipelineProvider).running, isTrue);
    expect(mic.isStreaming, isTrue);

    mic
      ..emit(_tone(300))
      ..emit(_tone(700, amp: 0.3))
      ..emit(_tone(1000));
    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(injector.events, ['+31', '-31']); // landing gear = N
  });

  group('push to talk', () {
    Future<(ProviderContainer, FakeGlobalHotkeyHook, FakeMicrophoneService, FakeInputInjector)>
        holding(List<String> says) async {
      final hook = FakeGlobalHotkeyHook();
      final mic = FakeMicrophoneService();
      final injector = FakeInputInjector();
      final c = await make(
        mic: mic,
        stt: FakeSpeechTranscriber(scripted: says),
        injector: injector,
        extra: [
          hotkeyHookProvider.overrideWithValue(hook),
          pushToTalkSupportedProvider.overrideWithValue(true),
        ],
      );
      c.listen(voicePipelineProvider, (_, _) {});
      await c.read(listenModeProvider.notifier).set(ListenMode.pushToTalk);
      await c.read(continuousListeningProvider.notifier).set(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return (c, hook, mic, injector);
    }

    Future<void> say(FakeGlobalHotkeyHook hook, FakeMicrophoneService mic) async {
      hook.simulate(down: true);
      mic.emit(_tone(700, amp: 0.3));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      hook.simulate(down: false);
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }

    test('a command needs no call word while the key is held', () async {
      final (c, hook, mic, injector) = await holding(['raise the landing gear']);
      expect(hook.key, HoldKey.period);
      expect(c.read(voicePipelineProvider).talkKey, HoldKey.period);
      await say(hook, mic);
      expect(injector.events, ['+31', '-31']);
    });

    test('a call word said anyway changes nothing', () async {
      final (_, hook, mic, injector) = await holding(['ship, raise the landing gear']);
      await say(hook, mic);
      expect(injector.events, ['+31', '-31']);
    });

    test('speech without the key does nothing', () async {
      final (_, _, mic, injector) = await holding(['ship, raise the landing gear']);
      mic
        ..emit(_tone(700, amp: 0.3))
        ..emit(_tone(1000));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(injector.events, isEmpty);
    });

    test('a new key is watched instead; choosing one watches nothing', () async {
      final (c, hook, _, _) = await holding([]);
      final f9 = HoldKey(token: 'f9', label: 'F9');
      c.read(choosingTalkKeyProvider.notifier).state = true;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(hook.isRunning, isFalse);
      await c.read(talkKeyProvider.notifier).set(f9);
      c.read(choosingTalkKeyProvider.notifier).state = false;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(hook.key, f9);
      expect((await SettingsStore.open()).talkKey, f9.stored);
    });

    test('always on watches no key and still needs the call word', () async {
      final (c, hook, mic, injector) = await holding(['raise the landing gear']);
      await c.read(listenModeProvider.notifier).set(ListenMode.alwaysOn);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(hook.isRunning, isFalse);
      expect(c.read(voicePipelineProvider).talkKey, isNull);
      mic
        ..emit(_tone(300))
        ..emit(_tone(700, amp: 0.3))
        ..emit(_tone(1000));
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(injector.events, isEmpty);
    });

    test('keys A.V.A presses itself do not open the mic', () async {
      final (c, hook, _, _) = await holding([]);
      final pressing = Completer<void>();
      unawaited(c.read(serialQueueProvider).enqueue('keys', () => pressing.future));
      hook.simulate(down: true);
      expect(c.read(talkHeldProvider), isFalse);
      hook.simulate(down: false);
      pressing.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      hook.simulate(down: true);
      expect(c.read(talkHeldProvider), isTrue);
    });
  });

  test('toggling off stops the stream', () async {
    final mic = FakeMicrophoneService();
    final c = await make(
      mic: mic,
      stt: FakeSpeechTranscriber(),
      injector: FakeInputInjector(),
    );
    c.listen(voicePipelineProvider, (_, _) {});

    await c.read(continuousListeningProvider.notifier).set(true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(mic.isStreaming, isTrue);

    await c.read(continuousListeningProvider.notifier).set(false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(mic.isStreaming, isFalse);
    expect(c.read(voicePipelineProvider).running, isFalse);
  });

  group('first launch with continuous listening already on', () {
    test('a late device list does not start the mic twice', () async {
      SharedPreferences.setMockInitialValues({
        'audio.input.continuousListening': true,
        'audio.input.deviceId': 'mic-usb-01',
      });
      final mic = _CountingMic(deviceListDelay: const Duration(milliseconds: 80));
      final c = await make(
        mic: mic,
        stt: FakeSpeechTranscriber(),
        injector: FakeInputInjector(),
      );
      c.listen(voicePipelineProvider, (_, _) {});

      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(mic.isStreaming, isTrue);
      expect(mic.startedOn, ['mic-usb-01'],
          reason: 'one start, on the saved device — not default first');
    });

    test('a rebuilt transcriber (new listener) keeps the mic capturing',
        () async {
      SharedPreferences.setMockInitialValues(
          {'audio.input.continuousListening': true});
      final mic = FakeMicrophoneService();
      final bump = Provider<int>((ref) => DateTime.now().microsecondsSinceEpoch);
      final c = await make(
        mic: mic,
        stt: FakeSpeechTranscriber(),
        injector: FakeInputInjector(),
        transcriber: (ref) {
          ref.watch(bump); // rebuilt whenever [bump] is invalidated
          return FakeSpeechTranscriber();
        },
      );
      c.listen(voicePipelineProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(mic.isStreaming, isTrue);

      c.invalidate(bump); // e.g. the sherpa hotwords finishing to load
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(c.read(voicePipelineProvider).running, isTrue);
      expect(mic.isStreaming, isTrue);
    });

    test('the old listener finishes closing the mic before the new one opens it',
        () async {
      SharedPreferences.setMockInitialValues(
          {'audio.input.continuousListening': true});
      final mic = _SlowStopMic();
      final bump = Provider<int>((ref) => DateTime.now().microsecondsSinceEpoch);
      final c = await make(
        mic: mic,
        stt: FakeSpeechTranscriber(),
        injector: FakeInputInjector(),
        transcriber: (ref) {
          ref.watch(bump);
          return FakeSpeechTranscriber();
        },
      );
      c.listen(voicePipelineProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(mic.isStreaming, isTrue);

      // The model changes: the old listener is disposed (its stop takes a
      // moment) while the new one is started on the same, shared microphone.
      c.invalidate(bump);
      await Future<void>.delayed(const Duration(milliseconds: 350));

      expect(mic.isStreaming, isTrue,
          reason: 'a late stop from the old listener must not end the new capture');
    });

    test('changing the speech model in the app keeps the mic capturing',
        () async {
      SharedPreferences.setMockInitialValues(
          {'audio.input.continuousListening': true});
      final mic = _SlowStopMic();
      final c = await make(
        mic: mic,
        stt: FakeSpeechTranscriber(),
        injector: FakeInputInjector(),
        realTranscriber: true,
        extra: [
          // Hotwords take a moment to build, so switching to a sherpa model
          // rebuilds the transcriber twice, as in the app.
          sherpaHotwordsProvider.overrideWith((ref) async {
            await Future<void>.delayed(const Duration(milliseconds: 80));
            return 'hot';
          }),
          // "Ready" as the real one is: it follows the transcriber it will use.
          speechReadyProvider.overrideWith((ref) async {
            if (ref.watch(sttModelProvider).engine == SttEngine.sherpa) {
              await ref.watch(sherpaHotwordsProvider.future);
            }
            ref.watch(speechTranscriberProvider);
            return true;
          }),
        ],
      );
      c.listen(voicePipelineProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(mic.isStreaming, isTrue, reason: 'capturing before the change');

      await c
          .read(sttModelProvider.notifier)
          .select(SttModel.sherpaTransducer);
      await Future<void>.delayed(const Duration(milliseconds: 600));

      expect(c.read(voicePipelineProvider).running, isTrue);
      expect(mic.isStreaming, isTrue, reason: 'capturing after the change');

      await c.read(sttModelProvider.notifier).select(SttModel.whisperFast);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(mic.isStreaming, isTrue, reason: 'and after changing back');
    });

    test('a microphone that is not ready on the first try is retried',
        () async {
      SharedPreferences.setMockInitialValues(
          {'audio.input.continuousListening': true});
      final mic = FakeMicrophoneService(failStart: true);
      final c = await make(
        mic: mic,
        stt: FakeSpeechTranscriber(),
        injector: FakeInputInjector(),
      );
      c.listen(voicePipelineProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(mic.isStreaming, isFalse);

      mic.failStart = false; // the device becomes available
      await Future<void>.delayed(const Duration(milliseconds: 1500));

      expect(mic.isStreaming, isTrue);
    });
  });

  test('rapid dependency churn never trips the mic-drop guard', () async {
    final mic = FakeMicrophoneService();
    final log = ConsoleLog();
    final c = await make(
      mic: mic,
      stt: FakeSpeechTranscriber(fallback: 'x'),
      injector: FakeInputInjector(),
      log: log,
    );
    c.listen(voicePipelineProvider, (_, _) {});

    // hammer the toggle + device selection, the way settling providers do
    for (var i = 0; i < 6; i++) {
      unawaited(c.read(continuousListeningProvider.notifier).set(i.isEven));
      final id = i.isEven ? 'mic-usb-01' : 'mic-array-01';
      unawaited(c.read(selectedMicProvider.notifier).select(
            AudioInputDevice(id: id, label: id),
          ));
    }
    await Future<void>.delayed(const Duration(milliseconds: 150));
    // settle ON
    await c.read(continuousListeningProvider.notifier).set(true);
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(c.read(voicePipelineProvider).running, isTrue);
    expect(mic.isStreaming, isTrue);
    expect(
      log.history.where((e) => e.message.contains('keeps dropping')),
      isEmpty,
    );
  });
}
