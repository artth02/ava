import 'package:ava/core/logging/console_log.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/screens/tactical/ask_field.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget child) => MaterialApp(
      theme: AvaTheme.build(),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      home: Scaffold(body: Center(child: child)),
    );

Color? _fill(WidgetTester tester) {
  final box = tester.widget<AnimatedContainer>(
      find.descendant(of: find.byType(AskSendButton), matching: find.byType(AnimatedContainer)));
  return (box.decoration! as BoxDecoration).color;
}

void main() {
  group('AskSendButton', () {
    testWidgets('a dim ring with nothing to send: tapping does nothing', (tester) async {
      var sent = 0;
      await tester.pumpWidget(_app(AskSendButton(ready: false, busy: false, label: 'Send', onPressed: () => sent++)));
      await tester.tap(find.byType(AskSendButton));
      expect(sent, 0);
      expect(_fill(tester), Colors.transparent);
    });

    testWidgets('filled in the accent once there is something: tapping sends', (tester) async {
      var sent = 0;
      await tester.pumpWidget(_app(AskSendButton(ready: true, busy: false, label: 'Send', onPressed: () => sent++)));
      await tester.tap(find.byType(AskSendButton));
      expect(sent, 1);
      expect(_fill(tester), AvaTheme.accent);
      expect(find.bySemanticsLabel('Send'), findsOneWidget);
    });

    testWidgets('a spinner while a turn runs, and no second send', (tester) async {
      var sent = 0;
      await tester.pumpWidget(_app(AskSendButton(ready: true, busy: true, label: 'Send', onPressed: () => sent++)));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(AskSendButton));
      expect(sent, 0);
    });
  });

  testWidgets('the field: the hint, the send lighting up as you type, the border on focus', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await SettingsStore.open();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        consoleLogProvider.overrideWithValue(ConsoleLog()),
        chatLogProvider.overrideWith(ChatLog.new),
      ],
      child: _app(const SizedBox(width: 600, child: AskField())),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Ask about ships, items, places…'), findsOneWidget);
    expect(_fill(tester), Colors.transparent);

    await tester.enterText(find.byType(TextField), 'where can I mine iron?');
    await tester.pumpAndSettle();
    expect(_fill(tester), AvaTheme.accent);

    final capsule = tester.widget<AnimatedContainer>(find
        .ancestor(of: find.byType(TextField), matching: find.byType(AnimatedContainer))
        .first);
    expect(((capsule.decoration! as BoxDecoration).border! as Border).top.color, AvaTheme.accent,
        reason: 'the field has focus');

    await tester.enterText(find.byType(TextField), '   ');
    await tester.pumpAndSettle();
    expect(_fill(tester), Colors.transparent, reason: 'spaces are nothing to send');
  });
}
