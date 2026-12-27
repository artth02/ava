import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/domain/telemetry/telemetry_link.dart';
import 'package:ava/game/presentation/widgets/game_flyout.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/screens/shell/profile_sidebar.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/voice_edges.dart';

/// The collapsed sidebar's game tile: a flyout beside it says whether the game
/// runs and opens each configuration section directly.
void main() {
  Future<AppHarness> open(WidgetTester tester, {bool running = false, Map<String, Object> prefs = const {}}) =>
      AppHarness.pump(
        tester,
        const SizedBox(width: 72, child: ProfileSidebar()),
        prefs: {'intent.engine': 'keyword', 'shell.sidebarCollapsed': true, ...prefs},
        overrides: [
          ...voiceEdges(),
          gameRunningProvider.overrideWith((ref) => Stream.value(running)),
          intentParserProvider.overrideWith((ref) async => const FakeIntentParser()),
        ],
      );

  Future<TestGesture> hoverTile(WidgetTester tester) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(GameFlyoutTarget)));
    await tester.pumpAndSettle();
    return mouse;
  }

  testWidgets('nothing shows until the pointer is on the game', (tester) async {
    final app = await open(tester);
    await app.settle(tester);
    expect(find.byType(GameFlyout), findsNothing);
    expect(find.bySemanticsLabel('Star Citizen is not running'), findsOneWidget);
  });

  testWidgets('hovering names the state and the sections', (tester) async {
    final app = await open(tester, running: true);
    await app.settle(tester);
    await hoverTile(tester);
    expect(find.byType(GameFlyout), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    for (final label in ['Keybinds', 'Lore', 'Live data', 'Persona', 'All configuration']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // Commands are all off by default, lore is on, live data and the persona are off.
    expect(find.text('0 on'), findsOneWidget);
    expect(find.text('On'), findsOneWidget);
    expect(find.text('Off'), findsNWidgets(2));
  });

  testWidgets('it stays while the pointer crosses to it and goes when it leaves', (tester) async {
    final app = await open(tester);
    await app.settle(tester);
    final mouse = await hoverTile(tester);

    await mouse.moveTo(tester.getCenter(find.text('Lore')));
    await tester.pump(kFlyoutCloseDelay * 2);
    expect(find.byType(GameFlyout), findsOneWidget);

    await mouse.moveTo(const Offset(600, 400));
    await tester.pump(kFlyoutCloseDelay * 2);
    await tester.pumpAndSettle();
    expect(find.byType(GameFlyout), findsNothing);
  });

  testWidgets('a section opens the configuration on it', (tester) async {
    final app = await open(tester);
    await app.settle(tester);
    final mouse = await hoverTile(tester);
    await mouse.moveTo(tester.getCenter(find.text('Live data')));
    await tester.pump();
    await mouse.down(tester.getCenter(find.text('Live data')));
    await mouse.up();
    await tester.pumpAndSettle();

    expect(find.byType(GameFlyout), findsNothing);
    expect(find.text('Configuration'), findsOneWidget);
    expect(find.text('Read from the running game'), findsOneWidget);
  });

  group('live data line', () {
    final l10n = lookupAppL10n(const Locale('en'));
    test('off wins over any link state', () {
      expect(liveDataDetail(l10n, false, TelemetryStatus.connected).text, 'Off');
    });
    test('each state says something of its own', () {
      final said = {
        for (final s in TelemetryStatus.values.where((s) => s != TelemetryStatus.off))
          s: liveDataDetail(l10n, true, s).text,
      };
      expect(said[TelemetryStatus.connected], 'Connected');
      expect(said[TelemetryStatus.passphraseNeeded], 'Needs a passphrase');
      expect(said[TelemetryStatus.passphraseRefused], 'Passphrase refused');
      expect(said.values.every((t) => t.isNotEmpty), isTrue);
    });
  });
}
