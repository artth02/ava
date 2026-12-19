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
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pipeline_overrides.dart';
import '../support/test_voice_listener.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({'audio.input.continuousListening': false}));

  Future<ProviderContainer> makeContainer({
    required bool probeFails,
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
        microphoneServiceProvider.overrideWithValue(FakeMicrophoneService()),
        micLevelProbeProvider.overrideWith(
          (ref) => MicLevelProbe(
              mic: FakeMicrophoneService(failStart: probeFails)),
        ),
        speechTranscriberProvider.overrideWithValue(FakeSpeechTranscriber()),
        speechEngineBootProvider.overrideWith((ref) async {}),
        inputInjectorProvider.overrideWithValue(FakeInputInjector()),
        ttsSpeakerProvider
            .overrideWith((ref) => FakeTtsSpeaker()),
        testShipLexiconOverride,
        testFocusGuardOverride,
        runtimeProvider.overrideWith((ref) async => keybinds),
        intentParserProvider
            .overrideWith((ref) async => const FakeIntentParser()),
        ...extra,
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

  testWidgets(
      'keeps following the level after the listener is replaced (model change)',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'audio.input.continuousListening': true});
    final listeners = <TestVoiceListener>[];
    final bump = Provider<int>((ref) => DateTime.now().microsecondsSinceEpoch);
    // A container that hands out a fresh, test-driven listener whenever [bump]
    // changes — what a new speech model does to the real one.
    final replaced = (await tester.runAsync(() => makeContainer(
      probeFails: false,
      extra: [
        voiceListenerProvider.overrideWith((ref) {
          ref.watch(bump);
          final l = TestVoiceListener();
          listeners.add(l);
          ref.onDispose(l.controller.close);
          return l;
        }),
      ],
    )))!;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: replaced,
        child: const MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: Scaffold(body: MicLevelMeter()),
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(replaced.read(voicePipelineProvider).running, isTrue);
    expect(listeners, hasLength(1));

    double fill() => ((tester
            .widgetList<CustomPaint>(find.descendant(
                of: find.byType(MicLevelMeter),
                matching: find.byType(CustomPaint)))
            .map((p) => p.painter)
            .whereType<CustomPainter>()
            .singleWhere((p) => p.runtimeType.toString() == '_LevelBarsPainter'))
        as dynamic)
        .fill as double;

    listeners.last.controller.add(0.05);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();
    expect(fill(), greaterThan(0), reason: 'follows the first listener');

    replaced.invalidate(bump); // the speech model changed
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(listeners.length, greaterThan(1));
    expect(replaced.read(voicePipelineProvider).running, isTrue);

    // a louder voice into the new listener must move the bars past the old one
    final before = fill();
    listeners.last.controller.add(0.15);
    await tester.pump(); // delivers the event...
    await tester.pump(); // ...and paints what it changed
    expect(fill(), greaterThan(before), reason: 'follows the replacement listener');
  });

  testWidgets('thin bars, with the trigger line standing out of them',
      (tester) async {
    await pump(tester, probeFails: false);
    final strip = find.byWidgetPredicate((w) =>
        w is CustomPaint &&
        w.painter.runtimeType.toString() == '_LevelBarsPainter');
    expect(tester.getSize(strip).height, 12);

    final bars = <RRect>[];
    final lines = <Rect>[];
    expect(
        tester.renderObject(strip),
        paints
          ..everything((method, arguments) {
            if (method == #drawRRect) bars.add(arguments.first as RRect);
            if (method == #drawRect) lines.add(arguments.first as Rect);
            return true;
          }));
    expect(bars, hasLength(28));
    expect(bars.every((b) => b.top == 3 && b.height == 6), isTrue);
    expect(lines.single.top, 0);
    expect(lines.single.height, 12);
  });

  testWidgets('shows the normal hint once capture starts', (tester) async {
    await pump(tester, probeFails: false);
    expect(
      find.text(
          'Speak normally · bars must cross the line to trigger listening.'),
      findsOneWidget,
    );
  });
}
