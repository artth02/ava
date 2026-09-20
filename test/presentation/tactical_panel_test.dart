import 'package:ava/core/logging/console_log.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/ava_state_provider.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/screens/tactical/console_log_view.dart';
import 'package:ava/presentation/screens/tactical/dev_query_field.dart';
import 'package:ava/presentation/screens/tactical/last_command_card.dart';
import 'package:ava/presentation/screens/tactical/tactical_panel.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:ava/presentation/widgets/ava_voice_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_voice_listener.dart';

class _LogPanel extends LogPanelVisible {
  _LogPanel(this.initial);
  final bool initial;
  @override
  bool build() => initial;

  @override
  Future<void> set(bool on) async => state = on; // no store in this test
}

Future<void> _pump(WidgetTester tester, {required bool logsShown}) async {
  SharedPreferences.setMockInitialValues({});
  final store = await SettingsStore.open();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      settingsStoreProvider.overrideWithValue(store),
      consoleLogProvider.overrideWithValue(ConsoleLog()),
      avaVisualStateProvider.overrideWithValue(AvaVisualState.idle),
      voiceListenerProvider.overrideWithValue(TestVoiceListener()),
      logPanelVisibleProvider.overrideWith(() => _LogPanel(logsShown)),
    ],
    child: MaterialApp(
      theme: AvaTheme.build(),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      home: const Scaffold(body: TacticalPanel()),
    ),
  ));
  await tester.pump();
}

void main() {
  testWidgets('logs shown: card, log history and the command field',
      (tester) async {
    await _pump(tester, logsShown: true);

    expect(find.byType(LastCommandCard), findsOneWidget);
    expect(find.byType(ConsoleLogView), findsOneWidget);
    expect(find.byType(DevQueryField), findsOneWidget);
  });

  testWidgets('logs hidden: only the card remains (no history, no field)',
      (tester) async {
    await _pump(tester, logsShown: false);

    expect(find.byType(LastCommandCard), findsOneWidget);
    expect(find.byType(ConsoleLogView), findsNothing);
    expect(find.byType(DevQueryField), findsNothing);
  });

  testWidgets('logs shown: the compact bars sit between the wordmark and the card',
      (tester) async {
    await _pump(tester, logsShown: true);

    expect(find.byType(AvaVoiceBars), findsOneWidget);
    expect(tester.getTopLeft(find.byType(AvaVoiceBars)).dy,
        lessThan(tester.getTopLeft(find.byType(LastCommandCard)).dy));
    expect(tester.getSize(find.byType(AvaVoiceBars)).height, lessThan(60));
  });

  testWidgets(
      'logs hidden: wide gap wordmark -> card, small gap card -> bars, '
      'tall bars, the pair sitting low below the wordmark', (tester) async {
    await _pump(tester, logsShown: false);

    expect(find.byType(AvaVoiceBars), findsOneWidget);
    final tagline = tester.getRect(find.text('ADVANCED VOICE ASSISTANT'));
    final card = tester.getRect(find.byType(LastCommandCard));
    final bars = tester.getRect(find.byType(AvaVoiceBars));
    final panel = tester.getRect(find.byType(TacticalPanel));

    final gapTitleToCard = card.top - tagline.bottom;
    final gapCardToBars = bars.top - card.bottom;
    expect(gapCardToBars, inInclusiveRange(0, 16)); // packed together
    expect(gapTitleToCard, greaterThan(gapCardToBars * 6)); // far from the title
    expect(bars.height, greaterThan(150)); // room for the wave to grow

    // The [card + bars] pair sits low: more air above it than below, and it
    // stays inside the panel.
    final below = panel.bottom - bars.bottom;
    expect(below, greaterThanOrEqualTo(0));
    expect(gapTitleToCard, greaterThan(below));
    // Centred horizontally in the panel.
    expect(bars.center.dx, closeTo(panel.center.dx, 1));
  });

  testWidgets('the tagline sits under the wordmark', (tester) async {
    await _pump(tester, logsShown: true);
    expect(find.text('AVA'), findsOneWidget);
    expect(find.text('ADVANCED VOICE ASSISTANT'), findsOneWidget);
    expect(tester.getTopLeft(find.text('ADVANCED VOICE ASSISTANT')).dy,
        greaterThan(tester.getBottomLeft(find.text('AVA')).dy - 1));
  });

  testWidgets('the card\'s Logs switch hides the log history', (tester) async {
    await _pump(tester, logsShown: true);
    expect(find.byType(ConsoleLogView), findsOneWidget);

    // (The log view has its own Verbose switch — target the card's.)
    await tester.tap(find.descendant(
        of: find.byType(LastCommandCard), matching: find.byType(Switch)));
    await tester.pump();

    expect(find.byType(ConsoleLogView), findsNothing);
    expect(find.byType(DevQueryField), findsNothing);
  });
}
