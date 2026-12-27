import 'dart:io';

import 'package:ava/core/audio/tts_capability_service.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/persona/persona_catalog.dart';
import 'package:ava/game/domain/persona/persona_pack.dart';
import 'package:ava/game/presentation/screens/persona_config_view.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/persona_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late ProviderContainer container;

  Future<void> pump(WidgetTester tester, {Map<String, Object> stored = const {}}) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(stored);
    container = ProviderContainer(overrides: [
      settingsStoreProvider.overrideWithValue(SettingsStore(await SharedPreferences.getInstance())),
      ttsCapabilitiesProvider.overrideWith((ref) async => const TtsCapabilities(kokoroModel: false)),
      // The bundled file read straight from disk: an asset load is real I/O that a widget test's clock never waits for.
      personaPackProvider.overrideWith((ref) => PersonaPack.fromJson(File(kPersonaCatalog.first.asset).readAsStringSync())),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AvaTheme.build(),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: const Scaffold(body: PersonaConfigView()),
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('is off by default and shows only the switch', (tester) async {
    await pump(tester);
    expect(find.text('Give A.V.A a personality'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(container.read(personaProvider), isNull);
  });

  testWidgets('turning it on offers Thursday, what to call the pilot, and a few lines to hear', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    expect(container.read(personaEnabledProvider), isTrue);
    expect(find.widgetWithText(ChoiceChip, 'Thursday'), findsOneWidget);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Thursday')).selected, isTrue);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'boss');
    expect(find.text('Hear a few lines'), findsOneWidget);
    expect(container.read(personaProvider), isNotNull);
  });

  testWidgets('the address can be renamed or switched off', (tester) async {
    await pump(tester, stored: {'persona.enabled': true});
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Captain');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Save'));
    await tester.pumpAndSettle();
    expect(container.read(personaAddressProvider), 'Captain');

    // The second switch is the address one.
    await tester.tap(find.byType(SwitchListTile).last);
    await tester.pumpAndSettle();
    expect(container.read(personaAddressProvider), '');
    expect(find.byType(TextField), findsNothing);
    expect(container.read(personaProvider)!.address, isEmpty);
  });
}
