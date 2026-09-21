import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/screens/tactical/command_trace_dialog.dart';
import 'package:ava/presentation/screens/tactical/last_command_card.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _LogPanel extends LogPanelVisible {
  _LogPanel(this.initial);
  final bool initial;
  @override
  bool build() => initial;

  @override
  Future<void> set(bool on) async => state = on; // no store in this test
}

class _Fixed extends LastExecutedCommand {
  _Fixed(this.cmd);
  final ExecutedCommand? cmd;
  @override
  ExecutedCommand? build() => cmd;
}

ExecutedCommand _command() {
  final t = TraceRecorder()
    ..add('Speech-to-text', TraceStepStatus.ok)
    ..add('Intent Engine', TraceStepStatus.ok)
    ..add('Keybind Resolver', TraceStepStatus.ok)
    ..add('Win32 Injection', TraceStepStatus.ok)
    ..skip('Spoken reply', 'spoken replies off');
  return ExecutedCommand(
    label: 'Flight-ready sequence',
    trace: t.finish('Executed'),
    at: DateTime(2026, 1, 1),
  );
}

ExecutedCommand _notInjected() {
  final t = TraceRecorder()
    ..add('Intent Engine', TraceStepStatus.ok)
    ..add('Keybind Resolver', TraceStepStatus.ok)
    ..skip('Win32 Injection', 'StarCitizen.exe not focused');
  return ExecutedCommand(
    label: 'Flight-ready sequence',
    trace: t.finish('not focused'),
    at: DateTime(2026, 1, 1),
    status: CommandRunStatus.notInjected,
  );
}

Widget _host(ExecutedCommand? cmd, {bool logsShown = true}) => ProviderScope(
      overrides: [
        lastExecutedCommandProvider.overrideWith(() => _Fixed(cmd)),
        logPanelVisibleProvider.overrideWith(() => _LogPanel(logsShown)),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: LastCommandCard()),
      ),
    );

void main() {
  testWidgets('shows an idle placeholder before any command executed', (tester) async {
    await tester.pumpWidget(_host(null));
    await tester.pumpAndSettle();
    expect(find.text('Idle'), findsOneWidget);
    expect(find.text('No command executed yet'), findsOneWidget);
    expect(find.text('Executed'), findsNothing);
    expect(find.text('DETAILS'), findsNothing);
  });

  testWidgets('a withheld injection shows a yellow warning, not success',
      (tester) async {
    await tester.pumpWidget(_host(_notInjected()));
    await tester.pumpAndSettle();

    expect(find.text('Not injected'), findsOneWidget);
    expect(find.text('Executed'), findsNothing);
    final j = tester.widget<Text>(find.text('J')).style!.color!;
    final k = tester.widget<Text>(find.text('K')).style!.color!;
    expect(j, AvaTheme.warn); // Win32 skipped -> yellow
    expect(k, AvaTheme.ok);
  });

  testWidgets('shows label, status, stage dots and a working Details button',
      (tester) async {
    await tester.pumpWidget(_host(_command()));
    await tester.pumpAndSettle();

    expect(find.text('Flight-ready sequence'), findsOneWidget);
    expect(find.text('Executed'), findsOneWidget);
    for (final s in ['S', 'I', 'K', 'J', 'R']) {
      expect(find.text(s), findsOneWidget);
    }

    Color dotColor(String letter) => tester
        .widget<Text>(find.text(letter))
        .style!
        .color!;
    expect(dotColor('K'), isNot(dotColor('R'))); // ok (green) vs skipped (yellow)

    await tester.tap(find.text('DETAILS'));
    await tester.pumpAndSettle();
    expect(find.byType(CommandTraceDialog), findsOneWidget);
  });

  testWidgets('shows the command''s key big, split into keycaps', (tester) async {
    final cmd = ExecutedCommand(
      label: 'Request landing / takeoff (ATC)',
      trace: TraceRecorder().finish('Executed'),
      at: DateTime(2026, 1, 1),
      keys: const [
        Keybind(action: 'v_atc_request', rawInput: 'Left Alt + N', scancodes: [0x38, 0x31]),
      ],
    );
    await tester.pumpWidget(_host(cmd));
    await tester.pumpAndSettle();

    expect(find.text('Left Alt'), findsOneWidget);
    expect(find.text('N'), findsOneWidget);
    expect(find.text('+'), findsOneWidget);
    // A lone chord is drawn large.
    expect(tester.widget<Text>(find.text('N')).style!.fontSize, 34);
  });

  testWidgets('an actionmaps.xml binding shows key names, not raw tokens',
      (tester) async {
    final cmd = ExecutedCommand(
      label: 'Lock / unlock doors',
      trace: TraceRecorder().finish('Executed'),
      at: DateTime(2026, 1, 1),
      keys: const [
        Keybind(
          action: 'v_toggle_door_locks',
          rawInput: 'kb1_rctrl+rbracket',
          keyTokens: ['rctrl', 'rbracket'],
          scancodes: [0x11D, 0x1B],
        ),
      ],
    );
    await tester.pumpWidget(_host(cmd));
    await tester.pumpAndSettle();

    expect(find.text('Right Ctrl'), findsOneWidget);
    expect(find.text(']'), findsOneWidget);
    expect(find.textContaining('kb1_'), findsNothing);
    expect(find.text('rbracket'), findsNothing);
  });

  testWidgets('a hold binding is tagged HOLD', (tester) async {
    final cmd = ExecutedCommand(
      label: 'Self destruct',
      trace: TraceRecorder().finish('Executed'),
      at: DateTime(2026, 1, 1),
      keys: const [
        Keybind(
          action: 'v_self_destruct',
          rawInput: 'Backspace (Hold)',
          keyTokens: ['backspace'],
          scancodes: [0x0E],
          holdMs: 3000,
        ),
      ],
    );
    await tester.pumpWidget(_host(cmd));
    await tester.pumpAndSettle();

    expect(find.text('Backspace'), findsOneWidget);
    expect(find.text('HOLD'), findsOneWidget);
  });

  testWidgets('several chords (a macro) shrink and all show', (tester) async {
    final cmd = ExecutedCommand(
      label: 'Prep for takeoff',
      trace: TraceRecorder().finish('Executed'),
      at: DateTime(2026, 1, 1),
      keys: const [
        Keybind(action: 'v_flight_ready', rawInput: 'Right Alt + R', scancodes: [0x138, 0x13]),
        Keybind(action: 'v_atc_request', rawInput: 'Left Alt + N', scancodes: [0x38, 0x31]),
      ],
    );
    await tester.pumpWidget(_host(cmd));
    await tester.pumpAndSettle();

    expect(find.text('Right Alt'), findsOneWidget);
    expect(find.text('Left Alt'), findsOneWidget);
    expect(tester.widget<Text>(find.text('Right Alt')).style!.fontSize, lessThan(34));
  });

  testWidgets('the key caps are centred in the free gap of the card',
      (tester) async {
    final cmd = ExecutedCommand(
      label: 'Toggle landing gear',
      trace: TraceRecorder().finish('Executed'),
      at: DateTime(2026, 1, 1),
      keys: const [
        Keybind(action: 'v_toggle_landing_system', rawInput: 'N', scancodes: [0x31]),
      ],
    );
    tester.view.physicalSize = const Size(1000, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(cmd));
    await tester.pumpAndSettle();

    final left = tester.getRect(find.byKey(const ValueKey('card-left')));
    final right = tester.getRect(find.byKey(const ValueKey('card-right')));
    final key = tester.getRect(find.text('N'));
    // The gap runs from the label group's right edge to the buttons' left edge
    // (minus the 12px spacer before them).
    final gapMid = (left.right + (right.left - 12)) / 2;
    expect(key.center.dx, closeTo(gapMid, 1.0));
  });

  testWidgets('no keys, no key display (idle card)', (tester) async {
    await tester.pumpWidget(_host(null));
    await tester.pumpAndSettle();
    expect(find.text('+'), findsNothing);
  });

  testWidgets('the Logs switch reflects and changes the log-panel setting',
      (tester) async {
    await tester.pumpWidget(_host(_command(), logsShown: true));
    await tester.pumpAndSettle();

    expect(find.text('LOGS'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('the idle card has the Logs switch but no Details button',
      (tester) async {
    await tester.pumpWidget(_host(null, logsShown: false));
    await tester.pumpAndSettle();

    expect(find.text('LOGS'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(find.text('DETAILS'), findsNothing);
  });
}
