import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/widgets/arrival.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart' show LoreTurnLogEnabled, loreTurnLogEnabledProvider;
import 'package:ava/presentation/screens/tactical/chat_bubbles.dart';
import 'package:ava/presentation/screens/tactical/chat_view.dart';
import 'package:ava/presentation/screens/tactical/command_lane.dart';
import 'package:ava/presentation/screens/tactical/details_dialog.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Chat extends ChatLog {
  _Chat(this.initial);
  final List<ChatMessage> initial;
  @override
  List<ChatMessage> build() => initial;
}

Widget _host(List<ChatMessage> chat, Widget body) => ProviderScope(
      overrides: [
        chatLogProvider.overrideWith(() => _Chat(chat)),
        loreTurnLogEnabledProvider.overrideWith(_LogOff.new),
      ],
      child: MaterialApp(
        theme: AvaTheme.build(),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: body),
      ),
    );

CommandTrace _withheld() => (TraceRecorder()
      ..add('Speech-to-text', TraceStepStatus.ok, detail: '"Ship, turn on lights."')
      ..add('Intent Engine', TraceStepStatus.ok, detail: 'toggle_lights conf=0.95')
      ..add('Keybind Resolver', TraceStepStatus.ok, detail: 'Toggle ship lights → L')
      ..skip('Win32 Injection', 'StarCitizen.exe not focused')
      ..disabled('Spoken reply', 'spoken replies turned off'))
    .finish('not focused');

CommandFeedback _lights() => CommandFeedback(
      status: CommandFeedbackStatus.notInjected,
      label: 'Toggle ship lights',
      trace: _withheld(),
      keys: const [Keybind(action: 'v_lights', rawInput: 'L', scancodes: [0x26])],
    );

AvaAnswer _answer(String text) => AvaAnswer(
      question: 'q',
      reply: LoreReply(
        answer: text,
        languageTag: 'en-US',
        mode: LoreReplyMode.template,
        outcome: LoreOutcome.answered,
      ),
    );

void main() {
  testWidgets('the lane lists only commands, as status strips', (tester) async {
    await tester.pumpWidget(_host([
      PilotMessage('where can I find Aron?', via: ChatInput.typed),
      _answer('You can buy it at Megumi Refueling.'),
      _lights(),
    ], const CommandLane()));

    expect(find.byType(CommandStripCard), findsOneWidget);
    expect(find.text('Toggle ship lights'), findsOneWidget);
    expect(find.textContaining('not focused'), findsNothing,
        reason: 'how it went is the colour and the track; the words are in DETAILS');
    expect(find.text('L'), findsOneWidget);
    expect(find.textContaining('Megumi'), findsNothing);
  });

  testWidgets("a new card lights its stages one after another, then rests", (tester) async {
    await tester.pumpWidget(_host([_lights()], const CommandLane()));
    Color colorOf(int i) => (tester
            .widget<AnimatedContainer>(find
                .descendant(of: find.byType(StageTrack), matching: find.byType(AnimatedContainer))
                .at(i))
            .decoration! as BoxDecoration)
        .color!;
    final dim = AvaTheme.textDim.withValues(alpha: 0.25);
    expect([for (var i = 0; i < 5; i++) colorOf(i)], everyElement(dim), reason: 'nothing reached yet');

    await tester.pump(const Duration(milliseconds: 300));
    expect(colorOf(0), isNot(dim), reason: 'speech-to-text lit first');
    expect(colorOf(4), dim, reason: 'the reply not yet');

    await tester.pumpAndSettle();
    expect([for (var i = 0; i < 5; i++) colorOf(i)], everyElement(isNot(dim)));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('hovering a stage pops a toast with its name and what it did',
      (tester) async {
    await tester.pumpWidget(_host([_lights()], const CommandLane()));
    expect(find.text('Win32 Injection'), findsNothing);

    final segments = find.descendant(
        of: find.byType(StageTrack), matching: find.byType(AnimatedContainer));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(segments.at(3)));
    await tester.pump();

    expect(find.text('Win32 Injection'), findsOneWidget);
    expect(find.text('StarCitizen.exe not focused'), findsOneWidget);
    expect(find.byType(Tooltip), findsNothing, reason: 'an overlay, never a Tooltip');

    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(find.text('Win32 Injection'), findsNothing);
  });

  testWidgets('DETAILS opens the trace as a flow with the total in the DETAILS modal',
      (tester) async {
    await tester.pumpWidget(_host([_lights()], const CommandLane()));

    await tester.tap(find.text('DETAILS'));
    await tester.pumpAndSettle();
    expect(find.byType(DetailsDialog), findsOneWidget);
    expect(find.byType(TraceFlow), findsOneWidget);
    for (final step in ['Mic', 'VAD', 'Speech-to-text', 'Intent Engine',
        'Keybind Resolver', 'Win32 Injection', 'Spoken reply']) {
      expect(find.text(step), findsOneWidget, reason: step);
    }
    expect(find.text('SKIPPED'), findsOneWidget);
    expect(find.text('DISABLED'), findsOneWidget);
    expect(find.text('TOTAL'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(DetailsDialog), findsNothing);
  });

  testWidgets('the timeline chat leaves commands to the lane', (tester) async {
    await tester.pumpWidget(_host([
      PilotMessage('Ship, turn on lights.', via: ChatInput.voice),
      _lights(),
      PilotMessage('where can I find Aron?', via: ChatInput.typed),
      _answer('You can buy it at Megumi Refueling.'),
    ], const ChatView(timeline: true, showCommands: false)));
    await tester.pump(kThinkingTime);
    await tester.pumpAndSettle();

    expect(find.byType(CommandFeedbackBubble), findsNothing);
    expect(find.text('where can I find Aron?'), findsOneWidget);
    expect(find.text('AVA'), findsOneWidget, reason: "A.V.A's name over its balloon");
    expect(
        tester.widget<Text>(find.text('AVA')).style!.fontFamily, AvaTheme.logoFontFamily);
    // Pilot right, A.V.A left.
    expect(tester.getCenter(find.text('where can I find Aron?')).dx,
        greaterThan(tester.getCenter(find.text('You can buy it at Megumi Refueling.')).dx));
  });
}

/// The "Keep a log of questions" switch, off: an answer shows no "Not right".
class _LogOff extends LoreTurnLogEnabled {
  @override
  bool build() => false;
}
