import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/voice_listener.dart';
import 'package:ava/game/domain/usecases/execute_voice_command.dart';
import 'package:ava/presentation/providers/ava_state_provider.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/widgets/ava_state_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
          // The widget only reads this when actually in the listening state
          // (see AvaStateLogo._syncLevelSub) — a real VoiceListener built
          // from fakes is enough to exercise that path without the full
          // pipeline container.
          voiceListenerProvider.overrideWithValue(
            VoiceListener(
              mic: FakeMicrophoneService(),
              transcriber: FakeSpeechTranscriber(),
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: AvaStateLogo(size: 28)),
        ),
      ),
    );
    // Not pumpAndSettle: the widget's own AnimationController repeats
    // forever, which would hang pumpAndSettle exactly like the mic-level
    // meter's live pipeline timer did — bounded pumps are enough to exercise
    // a few animation frames per state.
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
