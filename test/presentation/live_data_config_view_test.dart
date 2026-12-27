import 'package:ava/core/audio/tts_capability_service.dart';
import 'package:ava/core/platform/secret_protector_fake.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/telemetry/telemetry_link.dart';
import 'package:ava/game/domain/telemetry/warning_kinds.dart';
import 'package:ava/game/presentation/screens/live_data_config_view.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/spoken_warning_kinds_provider.dart';
import 'package:ava/presentation/providers/telemetry_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late ProviderContainer container;

  Future<void> pump(WidgetTester tester, {Map<String, Object> stored = const {}, bool voice = false}) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'telemetry.enabled': true, ...stored});
    final settings = SettingsStore(await SharedPreferences.getInstance());
    container = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(settings),
      secretProtectorProvider.overrideWithValue(FakeSecretProtector()),
      telemetryProvider.overrideWith(
        (ref) => Stream.value(const TelemetryConnection(TelemetryStatus.gameNotRunning)),
      ),
      ttsCapabilitiesProvider.overrideWith((ref) async => TtsCapabilities(kokoroModel: voice)),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AvaTheme.build(),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: const Scaffold(body: LiveDataConfigView()),
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  OutlinedButton button(WidgetTester tester, String label) =>
      tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, label));

  testWidgets('asks for the passphrase with its steps, and Save waits for one', (tester) async {
    await pump(tester);

    expect(find.text("Star Citizen isn't running."), findsOneWidget);
    expect(find.text('1. In the game, open Options > Comms, FOIP, VR & Head Tracking'), findsOneWidget);
    expect(button(tester, 'Save').onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'word');
    await tester.pump();
    expect(button(tester, 'Save').onPressed, isNotNull);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Passphrase saved on this PC'), findsOneWidget);
    expect(find.textContaining('1. In the game'), findsNothing);

    await tester.tap(find.text('Change'));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(find.text('Passphrase saved on this PC'), findsOneWidget);
  });

  testWidgets('warnings fold by group and each can be switched', (tester) async {
    await pump(tester, stored: {'telemetry.spokenWarnings': true});
    final total = WarningKind.values.length;

    // The first group is open, the others are folded.
    expect(find.text('Example: Hull at 55 percent.'), findsOneWidget);
    expect(find.text('Example: Oxygen at 45 percent.'), findsNothing);
    expect(find.text('$total of $total warnings on'), findsOneWidget);
    expect(button(tester, 'Reset to default').onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('switch-hull')));
    await tester.pump();
    expect(container.read(spokenWarningKindsProvider), isNot(contains(WarningKind.hull)));
    expect(find.text('${total - 1} of $total warnings on'), findsOneWidget);
    expect(find.text('7 of 8 on'), findsOneWidget);

    // Opening another group folds this one, and still says what is off.
    await tester.tap(find.text('Self'));
    await tester.pump();
    expect(find.text('Example: Hull at 55 percent.'), findsNothing);
    expect(find.text('Example: Oxygen at 45 percent.'), findsOneWidget);
    expect(find.textContaining('7 of 8 on · Hull off'), findsOneWidget);

    await tester.tap(find.text('Reset to default'));
    await tester.pump();
    expect(container.read(spokenWarningKindsProvider), {...WarningKind.values});
  });

  testWidgets('a group switch sets all of its warnings', (tester) async {
    await pump(tester, stored: {'telemetry.spokenWarnings': true});

    await tester.tap(find.byKey(const ValueKey('switch-group-pilot')));
    await tester.pump();
    for (final kind in WarningKind.inGroup(WarningGroup.pilot)) {
      expect(container.read(spokenWarningKindsProvider), isNot(contains(kind)));
    }

    // Some on, some off: a tap turns the rest on.
    await container.read(spokenWarningKindsProvider.notifier).set([WarningKind.health], on: true);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('switch-group-pilot')));
    await tester.pump();
    expect(container.read(spokenWarningKindsProvider), containsAll(WarningKind.inGroup(WarningGroup.pilot)));
  });

  testWidgets('the warning list is hidden while spoken warnings are off', (tester) async {
    await pump(tester);

    expect(find.text('Spoken warnings'), findsOneWidget);
    expect(find.text('Hear a sample'), findsNothing);
    expect(find.text('Example: Missile.'), findsNothing);
  });

  testWidgets('a warning cannot be heard without the reply voice', (tester) async {
    await pump(tester, stored: {'telemetry.spokenWarnings': true});
    await tester.pumpAndSettle();

    expect(button(tester, 'Hear a sample').onPressed, isNull);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.play_arrow).first).onPressed, isNull);
  });

  testWidgets('a warning can be heard once the reply voice is installed', (tester) async {
    await pump(tester, stored: {'telemetry.spokenWarnings': true}, voice: true);
    await tester.pumpAndSettle();

    expect(button(tester, 'Hear a sample').onPressed, isNotNull);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.play_arrow).first).onPressed, isNotNull);
  });
}
