import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/screens/shell/profile_sidebar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/voice_edges.dart';

/// The left rail: which game is selected, whether it is running, the four status
/// lines (voice, intent, microphone, speech model), and the Settings entry.
/// The status lines are what the player reads to know why voice is not working,
/// so each combination of "what is installed / allowed" has to say the right thing.
void main() {
  Future<AppHarness> open(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    FakeMicrophoneService? mic,
    FakeSpeechTranscriber? stt,
  }) =>
      AppHarness.pump(
        tester,
        const SizedBox(width: 232, child: ProfileSidebar()),
        prefs: {'intent.engine': 'keyword', ...prefs},
        overrides: [
          ...voiceEdges(mic: mic, stt: stt),
          // The real poller sleeps between probes; a timer left pending at the
          // end of a widget test is an error, so this screen gets a plain stream.
          gameRunningProvider.overrideWith((ref) => Stream.value(false)),
          intentParserProvider
              .overrideWith((ref) async => const FakeIntentParser()),
        ],
      );

  group('voice status', () {
    testWidgets('idle: the mic is not armed', (tester) async {
      await open(tester);
      expect(find.text('Mic idle'), findsOneWidget);
      expect(find.text('Microphone ready'), findsOneWidget);
      expect(find.text('Speech model ready'), findsOneWidget);
    });

    testWidgets('armed and everything installed: listening', (tester) async {
      await open(tester, prefs: {'audio.input.continuousListening': true});
      expect(find.text('Listening'), findsOneWidget);
    });

    testWidgets('armed but no speech engine: "no engine" and "not ready"',
        (tester) async {
      await open(
        tester,
        prefs: {'audio.input.continuousListening': true},
        stt: FakeSpeechTranscriber(ready: false),
      );
      expect(find.text('Voice: no engine'), findsOneWidget);
      expect(find.text('Speech model not ready'), findsOneWidget);
    });

    testWidgets('armed but the OS refuses the microphone: blocked',
        (tester) async {
      await open(
        tester,
        prefs: {'audio.input.continuousListening': true},
        mic: FakeMicrophoneService(permission: false),
      );
      expect(find.text('Mic blocked'), findsOneWidget);
      expect(find.text('Microphone blocked'), findsOneWidget);
    });

    testWidgets('permission granted but no input device: unavailable',
        (tester) async {
      await open(tester, mic: FakeMicrophoneService(devices: const []));
      expect(find.text('Microphone unavailable'), findsOneWidget);
    });
  });

  group('intent engine status', () {
    testWidgets('the keyword engine is a choice, so it reads as ready',
        (tester) async {
      await open(tester);
      expect(find.text('Intent ready (keyword)'), findsOneWidget);
    });

    testWidgets('embedding that fell back to bare keyword rules reads offline',
        (tester) async {
      await open(tester, prefs: {'intent.engine': 'embedding'});
      expect(find.text('Intent offline'), findsOneWidget);
    });
  });

  group('the rail itself', () {
    testWidgets('the header collapses and expands it, and is remembered',
        (tester) async {
      final app = await open(tester);
      expect(find.text('GAMES'), findsOneWidget);
      expect(app.container.read(sidebarCollapsedProvider), isFalse);

      await tester.tap(find.text('GAMES'));
      await tester.pumpAndSettle();
      expect(app.container.read(sidebarCollapsedProvider), isTrue);
      expect(find.text('GAMES'), findsNothing);
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect((await tester.runAsync(app.reopenSettings))!.sidebarCollapsed, isTrue);

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      expect(app.container.read(sidebarCollapsedProvider), isFalse);
      expect(find.text('GAMES'), findsOneWidget);
    });

    testWidgets('lists the game and shows it as selected', (tester) async {
      final app = await open(tester);
      expect(find.text('Star Citizen'), findsOneWidget);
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
