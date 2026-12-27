import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/fake_tts_capability_service.dart';
import 'package:ava/core/audio/stt_model.dart';
import 'package:ava/core/setup/artifact_manifest.dart' show TargetOs;
import 'package:ava/core/platform/global_hotkey_hook_fake.dart';
import 'package:ava/core/platform/hold_key.dart';
import 'package:ava/core/setup/dependency.dart';
import 'package:ava/domain/listen_mode.dart';
import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/dependency_install_provider.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:ava/presentation/screens/tactical/voice_settings_view.dart';
import 'package:ava/presentation/widgets/ava_slider.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_dependencies.dart';
import '../support/voice_edges.dart';

/// The Voice settings as a player uses them: pick the mic, the speech model and
/// the reply voice, tune the end-of-speech delay, switch listening / spoken
/// replies on and off. Each change must take effect *and* be remembered.
void main() {
  Future<AppHarness> open(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    FakeMicrophoneService? mic,
    FakeSpeechTranscriber? stt,
    FakeTtsCapabilityService? tts,
    FakeGlobalHotkeyHook? hook,
    FakeDependencyInstaller? installer,
    FakeDependencyProbe? probe,
    bool fineTune = true,
  }) async {
    final app = await AppHarness.pump(
        tester,
        const VoiceSettingsView(),
        // These tests start on whisper (an install from before the Zipformer
        // default); a test that needs another model says so.
        prefs: {'stt.model': 'whisperStandard', ...prefs},
        overrides: [
          // The Kokoro voices count as installed too, unless a test says not.
          ...voiceEdges(
              mic: mic,
              stt: stt,
              hook: hook,
              tts: tts ?? FakeTtsCapabilityService(kokoroModel: true)),
          // Nothing touches the real disk or network: by default every download
          // counts as installed (no buttons), unless a test says otherwise.
          dependencyProbeProvider.overrideWithValue(
              probe ?? FakeDependencyProbe(DependencyId.values.toSet())),
          dependencyInstallerProvider
              .overrideWithValue(installer ?? FakeDependencyInstaller()),
          // The whisper.cpp program only has a download on Windows; plan for it
          // whatever machine runs the test.
          dependencyTargetOsProvider.overrideWithValue(TargetOs.windows),
        ],
      );
    // Most tests tune the voice: open the drawer that holds the style and
    // the sliders (closed by default).
    final drawer = find.text('Fine-tune volume, speed and pitch');
    if (fineTune && drawer.evaluate().isNotEmpty) {
      await tester.tap(drawer);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }
    return app;
  }

  Future<void> choose<T>(WidgetTester tester, String current, String next) async {
    await tester.tap(find.text(current).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(next).last);
    await tester.pumpAndSettle();
  }

  testWidgets('lists the microphones and remembers the one you pick',
      (tester) async {
    final app = await open(tester);

    await choose<String?>(tester, 'System default', 'USB Headset Mic');

    expect(app.container.read(selectedMicProvider).value?.id, 'mic-usb-01');
    expect(
        (await tester.runAsync(app.reopenSettings))!.selectedMicId, 'mic-usb-01');
  });

  testWidgets('the system\'s default microphone is tagged with a middle dot',
      (tester) async {
    await open(tester);
    await tester.tap(find.text('System default').first);
    await tester.pumpAndSettle();

    expect(find.text('System Default · default'), findsOneWidget);
    expect(find.textContaining('•'), findsNothing);
  });

  testWidgets('without microphone access it says so and can ask for it',
      (tester) async {
    final mic = FakeMicrophoneService(permission: false);
    await open(tester, mic: mic);

    expect(find.text('Microphone access is not granted'), findsWidgets);
    await tester.tap(find.text('GRANT ACCESS'));
    await tester.pumpAndSettle();
    expect(mic.requestCount, 1);
  });

  testWidgets('a machine with no input devices is told so', (tester) async {
    await open(tester, mic: FakeMicrophoneService(devices: const []));
    expect(find.text('No input devices found'), findsOneWidget);
  });

  testWidgets('changing the speech model takes effect and is remembered',
      (tester) async {
    final app = await open(tester);
    expect(app.container.read(sttModelProvider), SttModel.whisperStandard);

    await choose<SttModel>(
        tester, 'Whisper Standard · best on clean speech', 'Whisper Tiny · near-instant');

    expect(app.container.read(sttModelProvider), SttModel.whisperFast);
    expect((await tester.runAsync(app.reopenSettings))!.sttModel, 'whisperFast');
  });

  testWidgets('the end-of-speech delay slider changes and keeps its value',
      (tester) async {
    final app = await open(tester);
    expect(app.container.read(sttHangoverProvider), 380);

    await tester.drag(find.byType(AvaSlider).first, const Offset(200, 0));
    await tester.pumpAndSettle();

    final ms = app.container.read(sttHangoverProvider);
    expect(ms, greaterThan(380));
    expect(ms, inInclusiveRange(200, 1200));
    expect((await tester.runAsync(app.reopenSettings))!.sttSilenceHangoverMs, ms);
  });

  testWidgets('continuous listening switches on and off, and is remembered',
      (tester) async {
    final app = await open(tester);
    final row = find.ancestor(
        of: find.text('Listening'), matching: find.byType(SwitchListTile));

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(app.container.read(continuousListeningProvider), isTrue);
    expect(
        (await tester.runAsync(app.reopenSettings))!.continuousListening, isTrue);

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(app.container.read(continuousListeningProvider), isFalse);
  });

  group('push to talk', () {
    const on = {'audio.input.continuousListening': true};
    const ptt = {...on, 'audio.input.listenMode': 'pushToTalk'};

    testWidgets('the tiles show only while listening, and the pick is kept',
        (tester) async {
      final app = await open(tester);
      expect(find.text('Push to talk'), findsNothing);
      await tester.tap(find.text('Listening'));
      await tester.pumpAndSettle();
      expect(find.text('Always on'), findsOneWidget);
      expect(find.text('Hold to talk'), findsNothing);

      await tester.tap(find.text('Push to talk'));
      await tester.pumpAndSettle();
      expect(find.text('Hold to talk'), findsOneWidget);
      expect(find.text('.'), findsOneWidget);
      expect((await tester.runAsync(app.reopenSettings))!.listenMode, 'pushToTalk');
    });

    testWidgets('talking over replies is for always on', (tester) async {
      final app = await open(tester, prefs: on);
      final row = find.text('Talk over replies');
      final had = row.evaluate().isNotEmpty; // Windows only
      await tester.tap(find.text('Push to talk'));
      await tester.pumpAndSettle();
      expect(row, findsNothing);
      await app.container.read(listenModeProvider.notifier).set(ListenMode.alwaysOn);
      await tester.pumpAndSettle();
      expect(row.evaluate().isNotEmpty, had);
    });

    Finder change() => find.text('CHANGE').first;

    testWidgets('CHANGE takes the next key, and warns when the game uses it',
        (tester) async {
      final app = await open(tester, prefs: ptt);
      expect(find.textContaining('keybindings use this key'), findsNothing);
      await tester.tap(change());
      await tester.pumpAndSettle();
      expect(find.text('Press the key you want'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.pumpAndSettle();
      expect(app.container.read(talkKeyProvider), HoldKey(token: 'n', label: 'N'));
      expect(app.container.read(choosingTalkKeyProvider), isFalse);
      expect(find.textContaining('Toggle landing gear'), findsOneWidget);
    });

    testWidgets('a mouse side button works; a click does not count',
        (tester) async {
      final app = await open(tester, prefs: ptt);
      await tester.tap(change());
      await tester.pumpAndSettle();
      final at = tester.getCenter(find.text('Press the key you want'));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(app.container.read(choosingTalkKeyProvider), isTrue);
      await tester.tapAt(at, buttons: kBackMouseButton, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(app.container.read(talkKeyProvider).token, 'mouse4');
      expect(find.text('Mouse 4'), findsOneWidget);
    });

    testWidgets('Esc and CANCEL keep the key', (tester) async {
      final app = await open(tester, prefs: ptt);
      await tester.tap(change());
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Hold to talk'), findsOneWidget);
      await tester.tap(change());
      await tester.pumpAndSettle();
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();
      expect(find.text('Hold to talk'), findsOneWidget);
      expect(app.container.read(talkKeyProvider), HoldKey.period);
    });

    testWidgets('AltGr is AltGr, not the Ctrl Windows sends before it',
        (tester) async {
      final app = await open(tester, prefs: ptt);
      await tester.tap(change());
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altRight);
      await tester.pumpAndSettle();
      expect(app.container.read(talkKeyProvider).token, 'ralt');

      await tester.tap(change());
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(app.container.read(talkKeyProvider).label, 'Left Ctrl');
    });

    testWidgets('closing the settings while choosing lets go', (tester) async {
      final app = await open(tester, prefs: ptt);
      await tester.tap(change());
      await tester.pumpAndSettle();
      await app.container.read(continuousListeningProvider.notifier).set(false);
      await tester.pumpAndSettle();
      expect(find.text('CANCEL'), findsNothing);
      expect(app.container.read(choosingTalkKeyProvider), isFalse);
    });

    testWidgets('the card follows the key, but not while typing in A.V.A',
        (tester) async {
      final hook = FakeGlobalHotkeyHook();
      final app = await open(tester, prefs: ptt, hook: hook);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      hook.simulate(down: true);
      await tester.pump();
      expect(find.text('Let go when you finish'), findsOneWidget);
      hook.simulate(down: false);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Hold to talk'), findsOneWidget);

      final context = tester.element(find.byType(VoiceSettingsView));
      showDialog<void>(
          context: context,
          builder: (_) => const Dialog(child: TextField(autofocus: true)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      hook.simulate(down: true);
      expect(app.container.read(talkHeldProvider), isFalse);
      hook.simulate(down: false);

      // The field keeps its focus while the game is in front: that counts.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      hook.simulate(down: true);
      expect(app.container.read(talkHeldProvider), isTrue);
      hook.simulate(down: false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 300));
    });
  });

  testWidgets('listening with no speech engine installed explains why it is off',
      (tester) async {
    await open(
      tester,
      prefs: {'audio.input.continuousListening': true},
      stt: FakeSpeechTranscriber(ready: false),
    );
    expect(find.textContaining('speech engine could not start'), findsOneWidget);
  });

  testWidgets('the reply voice is a card under spoken replies, its sliders '
      'in a closed Fine-tune drawer', (tester) async {
    await open(tester, fineTune: false);
    expect(find.text('Emma'), findsOneWidget);
    expect(find.text('British · Default · 1.00× · 0.0 st'), findsOneWidget);
    expect(find.text('HEAR'), findsOneWidget);
    expect(find.text('Speed'), findsNothing);
    expect(find.text('STYLE'), findsNothing);
    // Under the Spoken replies switch, not in a card of its own.
    expect(find.text('Reply voice'), findsNothing);
    expect(tester.getTopLeft(find.text('Emma')).dy,
        greaterThan(tester.getTopLeft(find.text('Spoken replies')).dy));

    await tester.tap(find.text('Fine-tune volume, speed and pitch'));
    await tester.pumpAndSettle();
    expect(find.text('Speed'), findsOneWidget);
    expect(find.text('STYLE'), findsOneWidget);

    await tester.tap(find.text('Fine-tune volume, speed and pitch'));
    await tester.pumpAndSettle();
    expect(find.text('Speed'), findsNothing);
  });

  testWidgets('Change lists the voices and picks one', (tester) async {
    final app = await open(tester, fineTune: false);
    await tester.tap(find.text('CHANGE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nova · bright').last);
    await tester.pumpAndSettle();

    expect(app.container.read(selectedVoiceProvider).label, 'Nova · bright');
    expect(find.text('Nova'), findsOneWidget);
  });

  testWidgets('with spoken replies off the voice is gone', (tester) async {
    final app = await open(tester);
    expect(find.text('STYLE'), findsOneWidget);

    await tester.tap(find.ancestor(
        of: find.text('Spoken replies'), matching: find.byType(SwitchListTile)));
    await tester.pumpAndSettle();

    expect(app.container.read(spokenRepliesProvider), isFalse);
    expect(find.text('Emma'), findsNothing);
    expect(find.text('HEAR'), findsNothing);
    expect(find.text('STYLE'), findsNothing);
  });

  testWidgets('the reply volume slider changes the volume', (tester) async {
    final app = await open(tester);
    final before = app.container.read(ttsVolumeProvider);

    await tester.drag(find.byType(AvaSlider).at(1), const Offset(-150, 0));
    await tester.pumpAndSettle();

    expect(app.container.read(ttsVolumeProvider), lessThan(before));
  });

  testWidgets('there is a speed slider, showing the current speed',
      (tester) async {
    await open(tester);
    expect(find.text('Speed'), findsOneWidget);
    expect(find.text('1.00×'), findsOneWidget);
  });

  testWidgets('dragging the speed slider changes the speed and remembers it',
      (tester) async {
    final app = await open(tester);
    expect(app.container.read(ttsSpeedProvider), 1.0);

    await tester.drag(find.byType(AvaSlider).at(2), const Offset(120, 0));
    await tester.pumpAndSettle();

    final speed = app.container.read(ttsSpeedProvider);
    expect(speed, greaterThan(1.0));
    expect(speed, lessThanOrEqualTo(kTtsSpeedMax));
    expect((await tester.runAsync(app.reopenSettings))!.ttsSpeed, speed);
  });

  group('downloading from the dropdowns', () {
    final download = find.byIcon(Icons.download_rounded);

    Future<void> let(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> openMenu(WidgetTester tester, String current) async {
      await tester.tap(find.text(current).first);
      await let(tester);
    }

    Future<void> openVoiceMenu(WidgetTester tester) =>
        openMenu(tester, 'CHANGE');

    /// Nothing downloaded, a fake installer to drive. The embedding model and
    /// the chosen speech model count as installed: these tests are about
    /// Kokoro, not the intent card or the speech-model notice.
    Future<({AppHarness app, FakeDependencyInstaller installer})> kokoro(
      WidgetTester tester, {
      FakeTtsCapabilityService? tts,
    }) async {
      final probe = FakeDependencyProbe({
        DependencyId.embeddingModel,
        DependencyId.whisperBinary,
        DependencyId.whisperModelStandard,
      });
      final installer = FakeDependencyInstaller(probe: probe);
      final app = await open(tester,
          installer: installer,
          probe: probe,
          tts: tts ?? FakeTtsCapabilityService());
      return (app: app, installer: installer);
    }

    group('reply voices (Kokoro)', () {
      testWidgets('a voice without the model has a download button in front',
          (tester) async {
        await kokoro(tester);
        await openVoiceMenu(tester);

        expect(download, findsWidgets);
        expect(find.text('not downloaded'), findsWidgets);
        // In front of the name, not behind it.
        final button = tester.getTopLeft(download.at(1)).dx;
        final name = tester.getTopLeft(find.text('Emma · British').last).dx;
        expect(button, lessThan(name));
      });

      testWidgets('once the model is installed the button is gone',
          (tester) async {
        await kokoro(tester,
            tts: FakeTtsCapabilityService(kokoroModel: true, qwenVoice: true));
        await openVoiceMenu(tester);
        expect(download, findsNothing);
        expect(find.text('ready'), findsWidgets);
      });

      testWidgets(
          'pressing it closes the menu, starts the download and shows its '
          'progress', (tester) async {
        final (:installer, :app) = await kokoro(tester);
        await openVoiceMenu(tester);

        await tester.tap(download.at(1));
        await let(tester);

        expect(installer.installs, [DependencyId.kokoroVoices]);
        expect(download, findsNothing, reason: 'the menu closed');
        expect(find.text('Downloading Reply voices · Kokoro (offline)…'),
            findsOneWidget);

        installer.tick(DownloadPhase.downloading,
            received: 100 * 1048576, total: 334 * 1048576);
        await let(tester);
        expect(
            find.text('Downloading Reply voices · Kokoro (offline) · '
                '100 MB / 334 MB'),
            findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(find.text('CANCEL'), findsOneWidget);

        installer.tick(DownloadPhase.extracting);
        await let(tester);
        expect(find.text('Unpacking Reply voices · Kokoro (offline)…'),
            findsOneWidget);
        expect(find.text('CANCEL'), findsNothing,
            reason: 'unpacking cannot be stopped');
      });

      testWidgets('Thursday has her own download, which brings the Qwen program first',
          (tester) async {
        final (:installer, :app) = await kokoro(tester,
            tts: FakeTtsCapabilityService(kokoroModel: true, qwenVoice: false));
        await openVoiceMenu(tester);
        expect(download, findsOneWidget, reason: 'only Thursday is missing her files');

        await tester.tap(download);
        await let(tester);

        expect(installer.installs, [DependencyId.qwenEngine]);
        expect(find.text('Downloading Voice engine · Qwen3-TTS server…'), findsOneWidget);
      });

      testWidgets('the bar fills as the download advances', (tester) async {
        final (:installer, :app) = await kokoro(tester);
        await openVoiceMenu(tester);
        await tester.tap(download.at(1));
        await let(tester);

        double value() => tester
            .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator))
            .value!;

        installer.tick(DownloadPhase.downloading,
            received: 25 * 1048576, total: 100 * 1048576);
        await let(tester);
        expect(value(), closeTo(0.25, 1e-9));

        installer.tick(DownloadPhase.downloading,
            received: 75 * 1048576, total: 100 * 1048576);
        await let(tester);
        expect(value(), closeTo(0.75, 1e-9));
      });

      testWidgets(
          'a voice in the reopened menu shows progress instead of the button',
          (tester) async {
        await kokoro(tester);
        await openVoiceMenu(tester);
        await tester.tap(download.at(1));
        await let(tester);

        await openVoiceMenu(tester);
        expect(download, findsOneWidget, reason: 'only Thursday still has a button');
        expect(find.byType(CircularProgressIndicator), findsWidgets);
      });

      testWidgets('Cancel stops the download and clears the progress',
          (tester) async {
        final (:installer, :app) = await kokoro(tester);
        await openVoiceMenu(tester);
        await tester.tap(download.at(1));
        await let(tester);
        installer.tick(DownloadPhase.downloading,
            received: 10 * 1048576, total: 334 * 1048576);
        await let(tester);

        await tester.tap(find.text('CANCEL'));
        await let(tester);

        expect(installer.cancelled, isTrue);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(find.textContaining('Downloading'), findsNothing);
      });

      testWidgets('a failure says why and Retry tries again', (tester) async {
        final (:installer, :app) = await kokoro(tester);
        await openVoiceMenu(tester);
        await tester.tap(download.at(1));
        await let(tester);

        await installer.fail(StateError('the download was cut short'));
        await let(tester);
        expect(find.text('Download failed: the download was cut short'),
            findsOneWidget);

        await tester.tap(find.text('RETRY'));
        await let(tester);
        expect(installer.installs, hasLength(2));
        expect(find.textContaining('Downloading'), findsOneWidget);
      });

      testWidgets(
          'when it finishes the voices turn ready and the button goes away',
          (tester) async {
        final caps = FakeTtsCapabilityService();
        final (:installer, :app) = await kokoro(tester, tts: caps);
        await openVoiceMenu(tester);
        await tester.tap(download.at(1));
        await let(tester);

        caps.kokoroModel = true; // the files are on disk
        await installer.finish();
        await let(tester);
        await let(tester); // the voice list re-probes

        expect(find.textContaining('Downloading'), findsNothing);
        await openVoiceMenu(tester);
        expect(download, findsOneWidget, reason: 'only Thursday still has a button');
        expect(find.text('ready'), findsWidgets);
      });
    });

    group('speech processing', () {
      Finder rowOf(String label) => find.ancestor(
          of: find.text(label).last, matching: find.byType(Row));

      testWidgets(
          'models that are not here have a button and "not downloaded"; '
          'installed ones do not', (tester) async {
        await open(tester,
            probe: FakeDependencyProbe({
              DependencyId.whisperBinary,
              DependencyId.whisperModelStandard,
              DependencyId.embeddingModel,
            }));
        await openMenu(tester, 'Whisper Standard · best on clean speech');

        // Standard is installed; the other four models are not.
        expect(download, findsNWidgets(4));
        expect(find.text('not downloaded'), findsNWidgets(4));
        expect(
            find.descendant(
                of: rowOf('Whisper Standard · best on clean speech').first,
                matching: download),
            findsNothing);
      });

      testWidgets(
          'the chosen model missing: a notice under the closed dropdown says '
          'so, with its size and a download', (tester) async {
        final probe = FakeDependencyProbe(
            {DependencyId.whisperBinary, DependencyId.embeddingModel});
        final installer = FakeDependencyInstaller(probe: probe);
        await open(tester,
            prefs: {'stt.model': 'sherpaTransducer'},
            installer: installer,
            probe: probe);
        await let(tester);

        final notice = find.byKey(const ValueKey('stt-missing-notice'));
        expect(notice, findsOneWidget);
        expect(
            find.descendant(
                of: notice,
                matching: find.textContaining(
                    'Sherpa Zipformer · recommended for commands is not '
                    'downloaded yet (180 MB)')),
            findsOneWidget);
        expect(find.textContaining('could not start'), findsNothing,
            reason: 'the notice says why; no second, vaguer line');

        await tester.tap(find.descendant(of: notice, matching: download));
        await let(tester);
        expect(installer.installs, [DependencyId.sherpaTransducer]);
        expect(notice, findsNothing,
            reason: 'the progress row takes over while it downloads');

        await installer.finish();
        await let(tester);
        expect(notice, findsNothing, reason: 'installed: nothing to say');
      });

      testWidgets('a whisper model\'s notice counts the program it needs too',
          (tester) async {
        await open(tester,
            prefs: {'stt.model': 'whisperFast'},
            probe: FakeDependencyProbe({DependencyId.embeddingModel}));
        await let(tester);
        // tiny.en 74 MB + whisper.cpp 20 MB.
        expect(find.textContaining('(94 MB)'), findsOneWidget);
      });

      testWidgets('the chosen model installed: no notice', (tester) async {
        await open(tester,
            probe: FakeDependencyProbe({
              DependencyId.whisperBinary,
              DependencyId.whisperModelStandard,
              DependencyId.embeddingModel,
            }));
        await let(tester);
        expect(find.byKey(const ValueKey('stt-missing-notice')), findsNothing);
      });

      testWidgets('everything installed: no buttons', (tester) async {
        await open(tester);
        await openMenu(tester, 'Whisper Standard · best on clean speech');
        expect(download, findsNothing);
        expect(find.text('not downloaded'), findsNothing);
      });

      testWidgets(
          'a whisper model downloads the whisper.cpp program first, then '
          'itself', (tester) async {
        final probe = FakeDependencyProbe({DependencyId.embeddingModel});
        final installer = FakeDependencyInstaller(probe: probe);
        await open(tester, installer: installer, probe: probe);
        await openMenu(tester, 'Whisper Standard · best on clean speech');

        await tester.tap(find.descendant(
            of: rowOf('Whisper Tiny · near-instant').first, matching: download));
        await let(tester);

        expect(installer.installs, [DependencyId.whisperBinary]);
        expect(find.textContaining('whisper.cpp'), findsOneWidget);

        await installer.finish();
        await let(tester);
        expect(installer.installs,
            [DependencyId.whisperBinary, DependencyId.whisperModelFast]);
        expect(find.textContaining('tiny.en'), findsOneWidget);

        await installer.finish();
        await let(tester);
        expect(find.textContaining('Downloading'), findsNothing,
            reason: 'all done: the progress row is gone');
        expect(
            probe.installed,
            containsAll([
              DependencyId.whisperBinary,
              DependencyId.whisperModelFast,
            ]));
      });

      testWidgets('a sherpa model downloads only itself', (tester) async {
        final probe = FakeDependencyProbe(
            {DependencyId.whisperBinary, DependencyId.embeddingModel});
        final installer = FakeDependencyInstaller(probe: probe);
        await open(tester, installer: installer, probe: probe);
        await openMenu(tester, 'Whisper Standard · best on clean speech');

        await tester.tap(find.descendant(
            of: rowOf('Sherpa Moonshine · fastest').first, matching: download));
        await let(tester);

        expect(installer.installs, [DependencyId.sherpaMoonshine]);
      });

      testWidgets('the bar under the speech model fills, and Cancel stops it',
          (tester) async {
        final probe = FakeDependencyProbe();
        final installer = FakeDependencyInstaller(probe: probe);
        await open(tester, installer: installer, probe: probe);
        await openMenu(tester, 'Whisper Standard · best on clean speech');
        await tester.tap(find.descendant(
            of: rowOf('Sherpa Moonshine · fastest').first, matching: download));
        await let(tester);

        installer.tick(DownloadPhase.downloading,
            received: 31 * 1048576, total: 124 * 1048576);
        await let(tester);
        expect(
            tester
                .widget<LinearProgressIndicator>(
                    find.byType(LinearProgressIndicator))
                .value,
            closeTo(0.25, 1e-9));

        await tester.tap(find.text('CANCEL'));
        await let(tester);
        expect(installer.cancelled, isTrue);
        expect(find.byType(LinearProgressIndicator), findsNothing);
      });

      testWidgets('choosing a model still selects it (the button is separate)',
          (tester) async {
        final app = await open(tester, probe: FakeDependencyProbe());
        await choose<SttModel>(tester, 'Whisper Standard · best on clean speech',
            'Whisper Tiny · near-instant');
        expect(app.container.read(sttModelProvider), SttModel.whisperFast);
      });
    });

    group('intent model', () {
      testWidgets('no card at all once it is installed', (tester) async {
        await open(tester); // default probe: everything installed
        expect(find.text('Intent model · MiniLM (384-d)'), findsNothing);
      });

      testWidgets(
          'missing: shows the card with a download button, no card once '
          'downloaded', (tester) async {
        final probe = FakeDependencyProbe(
            {DependencyId.whisperBinary, DependencyId.whisperModelStandard});
        final installer = FakeDependencyInstaller(probe: probe);
        await open(tester, installer: installer, probe: probe);

        expect(find.text('COMMAND UNDERSTANDING'), findsOneWidget);
        expect(find.text('Intent model · MiniLM (384-d)'), findsOneWidget);
        expect(find.text('DOWNLOAD'), findsOneWidget);

        await tester.tap(find.text('DOWNLOAD'));
        await let(tester);
        expect(installer.installs, [DependencyId.embeddingModel]);
        expect(find.textContaining('Downloading'), findsOneWidget);

        await installer.finish();
        await let(tester);
        await let(tester);
        expect(find.text('Intent model · MiniLM (384-d)'), findsNothing);
      });
    });
  });

  group('tuning the Kokoro voice', () {
    const styles = ['Default', 'Commanding', 'Velvet', 'Iron velvet'];

    Future<void> pickStyle(WidgetTester tester, String style) async {
      await tester.tap(find.text(style));
      await tester.pumpAndSettle();
    }

    /// The styles whose tile is marked as the one in use.
    List<String> litStyles(WidgetTester tester) => [
          for (final s in styles)
            if (tester
                .widgetList<Semantics>(find.ancestor(
                    of: find.text(s), matching: find.byType(Semantics)))
                .any((w) => w.properties.selected ?? false))
              s,
        ];

    testWidgets('the style tiles and a pitch slider at 0 semitones',
        (tester) async {
      await open(tester);
      expect(find.text('Pitch'), findsOneWidget);
      expect(find.text('0.0 st'), findsOneWidget);
      expect(litStyles(tester), ['Default']); // the untouched settings
      // Each style names the voice it switches to.
      expect(find.text('Kore · firm'), findsOneWidget);
    });

    testWidgets('picking a preset sets the voice, the pace and the pitch at once',
        (tester) async {
      final app = await open(tester);

      await pickStyle(tester, 'Velvet');

      expect(app.container.read(selectedVoiceProvider).id, 'af_nicole');
      expect(app.container.read(ttsSpeedProvider), closeTo(0.88, 1e-9));
      expect(app.container.read(ttsPitchProvider), closeTo(-1.0, 1e-9));
      expect(find.text('−1.0 st'), findsOneWidget);
      expect(find.text('0.88×'), findsOneWidget);
      expect(find.text('Nicole'), findsOneWidget); // the voice card
      // …and it is remembered by the next run.
      final saved = (await tester.runAsync(app.reopenSettings))!;
      expect(saved.ttsPitch, closeTo(-1.0, 1e-9));
      expect(saved.ttsSpeed, closeTo(0.88, 1e-9));
    });

    testWidgets('tuning away from a preset turns the style to Custom',
        (tester) async {
      final app = await open(tester);
      await pickStyle(tester, 'Velvet');
      expect(litStyles(tester), ['Velvet']);
      final tile = tester.getRect(find.text('Velvet'));
      expect(find.text('Custom'), findsNothing);

      // Speed is the third slider: end-of-speech delay, volume, speed, pitch.
      await tester.drag(find.byType(AvaSlider).at(2), const Offset(60, 0));
      await tester.pumpAndSettle();

      expect(app.container.read(ttsSpeedProvider), isNot(closeTo(0.88, 1e-3)));
      expect(find.text('Custom'), findsOneWidget);
      expect(litStyles(tester), isEmpty);
      // "Custom" appearing does not move the tiles.
      expect(tester.getRect(find.text('Velvet')), tile);
    });

    testWidgets('the pitch slider moves the pitch, inside its range, and '
        'remembers it', (tester) async {
      final app = await open(tester);

      await tester.drag(find.byType(AvaSlider).last, const Offset(-300, 0));
      await tester.pumpAndSettle();

      final pitch = app.container.read(ttsPitchProvider);
      expect(pitch, lessThan(0));
      expect(pitch, greaterThanOrEqualTo(kTtsPitchMin));
      expect(find.textContaining('−'), findsWidgets); // a proper minus sign
      expect((await tester.runAsync(app.reopenSettings))!.ttsPitch, pitch);
    });

    testWidgets('a narrow window puts the styles two by two', (tester) async {
      await open(tester);
      double top(String style) => tester.getTopLeft(find.text(style)).dy;
      expect(top('Velvet'), top('Default'));

      tester.view.physicalSize = const Size(520, 2600);
      await tester.pumpAndSettle();
      expect(top('Commanding'), top('Default'));
      expect(top('Velvet'), greaterThan(top('Default')));
      expect(top('Iron velvet'), top('Velvet'));
    });
  });

  testWidgets('Hear speaks a test phrase and moves to the next',
      (tester) async {
    final app = await open(tester);
    final first = app.container.read(ttsTestPhraseProvider);

    await tester.tap(find.text('HEAR'));
    await tester.pumpAndSettle();

    expect(app.container.read(ttsTestPhraseProvider), isNot(first));
  });
}
