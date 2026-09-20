import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/voice_listener.dart';
import 'package:ava/game/domain/usecases/execute_voice_command.dart';
import 'package:ava/presentation/providers/ava_state_provider.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/widgets/ava_state_logo.dart';
import 'package:ava/presentation/widgets/ava_voice_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_voice_listener.dart';

class _FixedOutcomeNotifier extends LastCommandOutcomeNotifier {
  _FixedOutcomeNotifier(this._outcome);
  final CommandOutcome? _outcome;

  @override
  CommandOutcome? build() {
    ref.onDispose(() {});
    return _outcome;
  }
}

void main() {
  Future<void> pumpState(
    WidgetTester tester,
    AvaVisualState state, {
    CommandOutcome? outcome,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          avaVisualStateProvider.overrideWithValue(state),
          lastCommandOutcomeProvider.overrideWith(
            () => _FixedOutcomeNotifier(outcome),
          ),
          // The bars subscribe to the listener's level stream — a real
          // VoiceListener built from fakes is enough without the full pipeline
          // container.
          voiceListenerProvider.overrideWithValue(
            VoiceListener(
              mic: FakeMicrophoneService(),
              transcriber: FakeSpeechTranscriber(),
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AvaStateLogo(size: 28, subtitle: 'Advanced Voice Assistant'),
                AvaVoiceBars.compact(size: 28),
                SizedBox(width: 400, height: 120, child: AvaVoiceBars.fill()),
              ],
            ),
          ),
        ),
      ),
    );
    // Bounded pumps: enough to run a few animation frames per state.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
  }

  for (final state in AvaVisualState.values) {
    testWidgets('renders without error in $state', (tester) async {
      await pumpState(
        tester,
        state,
        outcome: state == AvaVisualState.executed
            ? CommandOutcome.executed
            : null,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(AvaStateLogo), findsOneWidget);
    });
  }

  testWidgets('the wordmark shows the tagline upper-cased, and only when given',
      (tester) async {
    await pumpState(tester, AvaVisualState.idle);
    expect(find.text('AVA'), findsOneWidget);
    expect(find.text('ADVANCED VOICE ASSISTANT'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(), // a different override set needs a fresh scope
        overrides: [
          avaVisualStateProvider.overrideWithValue(AvaVisualState.idle),
        ],
        child: const MaterialApp(home: Scaffold(body: AvaStateLogo(size: 28))),
      ),
    );
    await tester.pump();
    expect(find.text('AVA'), findsOneWidget);
    expect(find.textContaining('VOICE'), findsNothing);
  });

  testWidgets('the fill variant adds bars as it gets wider', (tester) async {
    Future<int> barsAt(double width) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            avaVisualStateProvider.overrideWithValue(AvaVisualState.idle),
            voiceListenerProvider.overrideWithValue(TestVoiceListener()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                    width: width, height: 100, child: const AvaVoiceBars.fill()),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final painter = tester
          .widgetList<CustomPaint>(find.descendant(
              of: find.byType(AvaVoiceBars), matching: find.byType(CustomPaint)))
          .map((p) => p.painter)
          .whereType<CustomPainter>()
          .single;
      return (painter as dynamic).barCount as int;
    }

    final narrow = await barsAt(300);
    final wide = await barsAt(900);
    expect(wide, greaterThan(narrow));
    expect(narrow.isOdd && wide.isOdd, isTrue); // a bar sits dead centre
  });

  testWidgets('renders the red blink for a non-executed outcome',
      (tester) async {
    await pumpState(
      tester,
      AvaVisualState.executed,
      outcome: CommandOutcome.parseFailed,
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(AvaStateLogo), findsOneWidget);
  });

  testWidgets('morphs across a state transition without error',
      (tester) async {
    await pumpState(tester, AvaVisualState.idle);
    // Re-pump with a new override value mid-test to simulate the provider
    // actually changing state, then step through the ~350ms morph window.
    await pumpState(tester, AvaVisualState.listening);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await pumpState(tester, AvaVisualState.idle);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(tester.takeException(), isNull);
    expect(find.byType(AvaStateLogo), findsOneWidget);
  });
}
