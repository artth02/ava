import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/game/domain/telemetry/telemetry_link.dart';
import 'package:ava/game/presentation/screens/live/live_view.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/live_warnings_provider.dart';
import 'package:ava/presentation/providers/telemetry_providers.dart';
import 'package:ava/presentation/providers/wearing_providers.dart';
import 'package:ava/game/domain/loadout/personal_loadout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Stream<TelemetryConnection> connection, [Wearing? wearing]) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        telemetryProvider.overrideWith((ref) => connection),
        wearingProvider.overrideWith((ref) async => wearing),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: LiveView()),
      ),
    ));
    await tester.pump();
  }

  const connected = TelemetryConnection(
    TelemetryStatus.connected,
    LiveState(
      ship: (
        name: 'C8R Pisces',
        className: 'ANVL_C8R_Pisces',
        poweredOff: true,
        landed: true,
        gear: GearState.deployed,
        doorsOpen: false,
        doorsLocked: false,
        lightsOn: false,
        hull: 100,
        shields: null,
        shieldFaces: null,
        hydrogen: null,
        quantumFuel: null,
        weaponsReady: null,
        weapons: null,
        flares: null,
        noise: null,
        quantum: null,
        destination: null,
        secondsToArrival: null,
      ),
      warnings: {LiveWarning.proximity},
    ),
  );

  testWidgets('shows the ship, what powered off hides, and warnings', (tester) async {
    await pump(tester, Stream.value(connected));

    expect(find.text('C8R Pisces'), findsOneWidget);
    expect(find.text('Powered off · Landed · Gear down · Doors closed'), findsOneWidget);
    expect(find.text('Power it on to read shields and fuel.'), findsOneWidget);
    expect(find.text('Proximity'), findsOneWidget);
    expect(find.text('Shields'), findsNothing);
  });

  testWidgets('names what is worn, what was taken off and what is not known', (tester) async {
    await pump(
      tester,
      Stream.value(connected),
      const Wearing(pieces: {BodySlot.core: WornPiece('Palatino Core', otherVariant: true), BodySlot.helmet: null}),
    );

    expect(find.text('Palatino Core (new variant)'), findsOneWidget);
    expect(find.text('Not worn'), findsOneWidget);
    expect(find.text('Undersuit'), findsOneWidget);
  });

  testWidgets('says why there is nothing to show', (tester) async {
    await pump(tester, Stream.value(const TelemetryConnection(TelemetryStatus.gameNotRunning)));

    expect(find.text("Star Citizen isn't running."), findsOneWidget);
  });

  test('a warning stays for a while after the game drops it', () async {
    final states = [
      const TelemetryConnection(TelemetryStatus.connected, LiveState(warnings: {LiveWarning.proximity})),
      const TelemetryConnection(TelemetryStatus.connected, LiveState()),
    ];
    final container = ProviderContainer(
      overrides: [telemetryProvider.overrideWith((ref) => Stream.fromIterable(states))],
    );
    addTearDown(container.dispose);
    container.listen(liveWarningsProvider, (_, _) {});
    await pumpEventQueue();

    expect(container.read(liveWarningsProvider), {LiveWarning.proximity});
    await Future<void>.delayed(kWarningHold + const Duration(milliseconds: 200));
    expect(container.read(liveWarningsProvider), isEmpty);
  });
}
