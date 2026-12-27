import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/screens/shell/profile_sidebar.dart';
import 'package:ava/presentation/widgets/key_cap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/voice_edges.dart';

/// The left rail: which game is selected and whether it is running, the voice
/// card (what the mic is doing, its on/off button, and what stops A.V.A
/// hearing) and the Settings entry. The card is what the player reads to know
/// why voice is not working, so each combination of "what is installed /
/// allowed" has to say the right thing and offer the way out.
void main() {
  const listening = {'audio.input.continuousListening': true};
  const muted = {'audio.input.continuousListening': false};

  Future<AppHarness> open(
    WidgetTester tester, {
    Map<String, Object> prefs = listening,
    FakeMicrophoneService? mic,
    FakeSpeechTranscriber? stt,
    bool running = false,
  }) =>
      AppHarness.pump(
        tester,
        const SizedBox(width: 232, child: ProfileSidebar()),
        prefs: {'intent.engine': 'keyword', ...prefs},
        overrides: [
          ...voiceEdges(mic: mic, stt: stt),
          // The real poller sleeps between probes; a timer left pending at the
          // end of a widget test is an error, so this screen gets a plain stream.
          gameRunningProvider.overrideWith((ref) => Stream.value(running)),
          intentParserProvider
              .overrideWith((ref) async => const FakeIntentParser()),
        ],
      );

  group('voice card', () {
    testWidgets('listening with everything installed: always on, all ready',
        (tester) async {
      await open(tester);
      expect(find.text('Listening'), findsOneWidget);
      expect(find.text('Always on'), findsOneWidget);
      expect(find.text('All systems ready'), findsOneWidget);
      expect(find.text('Fix'), findsNothing);
    });

    testWidgets('push to talk draws the key to hold', (tester) async {
      await open(tester,
          prefs: {...listening, 'audio.input.listenMode': 'pushToTalk'});
      expect(find.text('Listening'), findsOneWidget);
      expect(find.text('Hold'), findsOneWidget);
      expect(find.widgetWithText(KeyCap, '.'), findsOneWidget);
      expect(find.text('to talk'), findsOneWidget);
    });

    testWidgets('the mic button turns listening off and on, and it is saved',
        (tester) async {
      final app = await open(tester);

      await tester.tap(find.byTooltip('Turn listening off'));
      await app.settle(tester);
      expect(app.container.read(continuousListeningProvider), isFalse);
      expect(find.text('Mic off'), findsOneWidget);
      expect(find.text('Click the mic to listen'), findsOneWidget);
      expect((await tester.runAsync(app.reopenSettings))!.continuousListening,
          isFalse);

      await tester.tap(find.byTooltip('Turn listening on'));
      await app.settle(tester);
      expect(find.text('Listening'), findsOneWidget);
    });

    testWidgets('no speech model: says so, and Fix opens the voice settings',
        (tester) async {
      await open(tester, stt: FakeSpeechTranscriber(ready: false));
      expect(find.text("Can't hear you yet"), findsOneWidget);
      expect(find.text("The speech model isn't installed"), findsOneWidget);
      expect(find.text('All systems ready'), findsNothing);

      await tester.tap(find.text('Fix'));
      await tester.pumpAndSettle();
      expect(find.text('VOICE INPUT'), findsOneWidget);
    });

    testWidgets('a refused microphone says how to allow it, and Try again asks '
        'the system again', (tester) async {
      final mic = FakeMicrophoneService(permission: false);
      final app = await open(tester, mic: mic);
      expect(
          find.text(
              'The microphone is blocked. Allow it in your system settings.'),
          findsOneWidget);

      mic.permission = true;
      await tester.tap(find.text('Try again'));
      await app.settle(tester);
      expect(find.text("Can't hear you yet"), findsNothing);
      expect(find.text('Listening'), findsOneWidget);
    });

    testWidgets('permission granted but no input device', (tester) async {
      await open(tester,
          prefs: muted, mic: FakeMicrophoneService(devices: const []));
      expect(find.text('No microphone found'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('the keyword engine is a choice, so it reads as ready',
        (tester) async {
      await open(tester, prefs: muted);
      expect(find.text('All systems ready'), findsOneWidget);
    });

    testWidgets('embedding that fell back to bare keyword rules says matching '
        'is basic, with a Fix', (tester) async {
      await open(tester, prefs: {...listening, 'intent.engine': 'embedding'});
      expect(find.text('Basic command matching'), findsOneWidget);
      expect(find.text('Fix'), findsOneWidget);
      // Still hearing: it is not a blocking problem.
      expect(find.text('Listening'), findsOneWidget);
    });
  });

  group('the rail itself', () {
    testWidgets('the chevron collapses and expands it, and is remembered',
        (tester) async {
      final app = await open(tester);
      expect(find.text('Star Citizen'), findsOneWidget);
      expect(app.container.read(sidebarCollapsedProvider), isFalse);

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      expect(app.container.read(sidebarCollapsedProvider), isTrue);
      expect((await tester.runAsync(app.reopenSettings))!.sidebarCollapsed, isTrue);

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      expect(app.container.read(sidebarCollapsedProvider), isFalse);
    });

    testWidgets('collapsed: the game and the mic are still there',
        (tester) async {
      final app = await AppHarness.pump(
        tester,
        const SizedBox(width: 72, child: ProfileSidebar()),
        prefs: {
          'intent.engine': 'keyword',
          'shell.sidebarCollapsed': true,
          ...listening,
        },
        overrides: [
          ...voiceEdges(),
          gameRunningProvider.overrideWith((ref) => Stream.value(true)),
          intentParserProvider
              .overrideWith((ref) async => const FakeIntentParser()),
        ],
      );
      await app.settle(tester);
      expect(find.bySemanticsLabel('Star Citizen is running'), findsOneWidget);
      expect(find.byTooltip('Listening · Turn listening off'), findsOneWidget);
      expect(find.text('All systems ready'), findsNothing);
    });

    testWidgets('the game says whether it is running', (tester) async {
      await open(tester, running: true);
      expect(find.text('Running'), findsOneWidget);
    });

    testWidgets('lists the game and shows it as selected', (tester) async {
      final app = await open(tester);
      expect(find.text('Star Citizen'), findsOneWidget);
      expect(find.text('Not running'), findsOneWidget);
      expect(app.container.read(activeProfileProvider).id, 'star_citizen');
    });

    testWidgets('the game cog opens the game configuration', (tester) async {
      await open(tester);
      await tester.tap(find.byIcon(Icons.settings_outlined).first);
      await tester.pumpAndSettle();
      expect(find.text('Configuration'), findsOneWidget);
    });

    testWidgets('the Settings row opens the voice settings', (tester) async {
      await open(tester);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      // The dialog shows the settings cards.
      expect(find.text('VOICE INPUT'), findsOneWidget);
    });
  });
}
