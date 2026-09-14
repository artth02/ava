import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/audio/mic_level_probe.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/screens/tactical/mic_level_meter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pipeline_overrides.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> makeContainer({required bool probeFails}) async {
    final store = await SettingsStore.open();
    final keybinds = DefaultKeymapRepository(
      assetKey: 'assets/game/defaults/star_citizen_keybinds.json',
      fromAsset: false,
    );
    await keybinds.load();

    final c = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        microphoneServiceProvider.overrideWithValue(FakeMicrophoneService()),
        micLevelProbeProvider.overrideWith(
          (ref) => MicLevelProbe(
              mic: FakeMicrophoneService(failStart: probeFails)),
        ),
        speechTranscriberProvider.overrideWithValue(FakeSpeechTranscriber()),
        speechEngineBootProvider.overrideWith((ref) async {}),
        inputInjectorProvider.overrideWithValue(FakeInputInjector()),
        ttsSpeakerProvider
            .overrideWith((ref, engine) => FakeTtsSpeaker(engine: engine)),
        testShipLexiconOverride,
        testFocusGuardOverride,
        runtimeProvider.overrideWith((ref) async => keybinds),
        intentParserProvider
            .overrideWith((ref) async => const FakeIntentParser()),
      ],
    );
    addTearDown(c.dispose);
    await c.read(runtimeProvider.future);
    await c.read(intentParserProvider.future);
    return c;
  }

  Future<void> pump(WidgetTester tester, {required bool probeFails}) async {
    // runAsync: makeContainer() does real (non-Timer) async I/O (file read,
    // SharedPreferences plugin channel) that won't resolve inside
    // testWidgets' fake-async zone otherwise.
    final container =
        (await tester.runAsync(() => makeContainer(probeFails: probeFails)))!;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: Scaffold(body: MicLevelMeter()),
        ),
      ),
    );
    // Not pumpAndSettle: the full pipeline container includes KeymapWatcher's
    // periodic file-poll timer, which keeps scheduling frames forever and
    // makes pumpAndSettle hang. A couple of bounded pumps is enough for the
    // post-frame _resync callback's async start()/catch to resolve.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('shows an error caption when the device fails to open',
      (tester) async {
    await pump(tester, probeFails: true);
    expect(find.text("Couldn't open this microphone."), findsOneWidget);
  });

  testWidgets('shows the normal hint once capture starts', (tester) async {
    await pump(tester, probeFails: false);
    expect(
      find.text(
          'Speak normally — bars must cross the line to trigger listening.'),
      findsOneWidget,
    );
  });
}
