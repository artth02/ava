import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/screens/tactical/command_trace_dialog.dart';
import 'package:ava/presentation/screens/tactical/last_command_card.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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

Widget _host(ExecutedCommand? cmd) => ProviderScope(
      overrides: [
        lastExecutedCommandProvider.overrideWith(() => _Fixed(cmd)),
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
}
