import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/game/domain/telemetry/telemetry_link.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ava/game/presentation/screens/live/live_view.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/live_warnings_provider.dart';
import 'package:ava/presentation/providers/telemetry_providers.dart';
import 'package:ava/presentation/providers/wearing_providers.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:ava/game/domain/loadout/personal_loadout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Stream<TelemetryConnection> connection, [Wearing? wearing]) async {
    // Out of a ship the screen asks which one was last been in, and that
    // follows the "Live data" switch.
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(ProviderScope(
      overrides: [
        settingsStoreProvider.overrideWithValue(settings),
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
    expect(find.text('Landed'), findsOneWidget);
    expect(find.textContaining('Power it on to read shields and fuel.'), findsOneWidget);
    expect(find.text('Gear down · Doors closed'), findsOneWidget);
    expect(find.text('Proximity'), findsOneWidget);
    expect(find.text('Shields'), findsNothing);
    expect(find.text('No contract tracked'), findsOneWidget);
  });

  LiveShip ship({QuantumStatus? quantum, int shields = 0, int flares = 12}) => (
        name: 'Centaurus',
        className: 'RSI_Constellation',
        poweredOff: false,
        landed: false,
        gear: GearState.retracted,
        doorsOpen: false,
        doorsLocked: false,
        lightsOn: false,
        hull: 54,
        shields: shields,
        shieldFaces: '40 · 0',
        hydrogen: 100,
        quantumFuel: 96,
        weaponsReady: 3,
        weapons: 4,
        flares: flares,
        noise: 5,
        quantum: quantum,
        destination: 'Nyx I',
        secondsToArrival: 25,
      );

  testWidgets('in quantum travel the arrival shows and shields read off', (tester) async {
    await pump(
      tester,
      Stream.value(TelemetryConnection(
        TelemetryStatus.connected,
        LiveState(ship: ship(quantum: QuantumStatus.travelling)),
      )),
    );

    expect(find.text('Quantum travel to Nyx I'), findsOneWidget);
    expect(find.text('0:25'), findsOneWidget);
    expect(find.text('off'), findsOneWidget);
    expect(find.text('Faces'), findsNothing);
    expect(find.text('3 of 4'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('under fire the troubled readings are coloured and the countdown gives way', (tester) async {
    await pump(
      tester,
      Stream.value(TelemetryConnection(
        TelemetryStatus.connected,
        LiveState(
          ship: ship(quantum: QuantumStatus.travelling, shields: 22, flares: 0),
          warnings: const {LiveWarning.missile},
        ),
      )),
    );

    expect(find.text('Missile'), findsOneWidget);
    expect(tester.widget<Text>(find.text('22%')).style?.color, AvaTheme.danger);
    expect(tester.widget<Text>(find.text('54%')).style?.color, AvaTheme.warn);
    // No flares left, in the big figures (a shield face reads 0 too).
    final flares = find.byWidgetPredicate((w) => w is Text && w.data == '0' && w.style?.fontSize == 19);
    expect(tester.widget<Text>(flares).style?.color, AvaTheme.warn);
    expect(find.text('0:25'), findsNothing);
  });

  testWidgets('outside, the air and the suit are read', (tester) async {
    await pump(
      tester,
      Stream.value(const TelemetryConnection(
        TelemetryStatus.connected,
        LiveState(
          pilot: (posture: Posture.onFoot, role: null, health: 86, oxygen: 31, hunger: 80, thirst: 80),
          place: (
            name: 'Nyx I',
            system: 'Nyx',
            jurisdiction: null,
            armistice: false,
            temperature: -48,
            radiation: 0,
            breathable: false,
            pressure: 0,
            gravity: 1,
          ),
        ),
      )),
      const Wearing(pieces: {}, stats: null),
    );

    expect(find.text('Outside'), findsOneWidget);
    expect(find.text('No breathable air'), findsOneWidget);
    expect(find.text('31%'), findsOneWidget);
    expect(find.text('-48 °C'), findsOneWidget);
    expect(find.text('Not in a ship'), findsOneWidget);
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
