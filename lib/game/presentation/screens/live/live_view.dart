import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/countermeasure_load_provider.dart';
import '../../../../presentation/providers/last_ship_provider.dart';
import '../../../../presentation/providers/live_warnings_provider.dart';
import '../../../../presentation/providers/telemetry_providers.dart';
import '../../../../presentation/providers/wearing_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../../presentation/widgets/smooth_scroll.dart';
import '../../../domain/loadout/gear_stats.dart';
import '../../../domain/loadout/personal_loadout.dart';
import '../../../domain/telemetry/game_telemetry.dart';
import '../../../domain/telemetry/live_focus.dart';
import '../../../domain/telemetry/telemetry_link.dart';

/// The Live section: what the running game reports, right now. Read only, and
/// nothing is kept. Unknown is a dash.
///
/// Every reading is on screen as a bar or a labelled value, and each keeps its
/// place: ship on one side, pilot and surroundings on the other, the suit
/// below. Problems show on top, and amber and red mean trouble only.
class LiveView extends ConsumerWidget {
  const LiveView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final connection = ref.watch(telemetryProvider).value;
    final warnings = ref.watch(liveWarningsProvider);
    final state = connection?.state;
    final wearing = ref.watch(wearingProvider).value;

    if (connection == null || state == null) {
      return _Offline(text: _offlineText(l10n, connection?.status));
    }

    final last = state.ship == null ? ref.watch(lastShipProvider) : null;
    final load = ref.watch(countermeasureLoadProvider);
    final rated = wearing?.stats?.temperature;
    final focus = liveFocus(state, warnings, rated: rated);

    final ship = _shipSection(l10n, state.ship, last, focus, load);
    final rest = <Widget>[
      if (state.pilot case final pilot?) _youSection(l10n, pilot),
      if (state.place case final place?) _surroundings(l10n, place, focus, rated),
    ];

    return SmoothScroll(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 12 + MediaQuery.paddingOf(context).bottom),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(state: state, focus: focus),
                if (warnings.isNotEmpty || focus.alerts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _Warnings(warnings, focus.alerts),
                ],
                LayoutBuilder(builder: (context, box) {
                  if (box.maxWidth < 640) {
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [ship, ...rest]);
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 40,
                    children: [
                      Expanded(child: ship),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rest)),
                    ],
                  );
                }),
                if (wearing != null) _suit(l10n, wearing, temperatureShown: state.place != null),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _offlineText(AppL10n l10n, TelemetryStatus? status) => switch (status) {
      TelemetryStatus.off => l10n.liveOff,
      TelemetryStatus.gameNotRunning => l10n.liveDataGameNotRunning,
      TelemetryStatus.passphraseNeeded => l10n.liveOff,
      TelemetryStatus.frozen => l10n.liveDataFrozen,
      TelemetryStatus.passphraseRefused => l10n.liveDataRefused,
      TelemetryStatus.notOffered => l10n.liveDataNotOffered,
      TelemetryStatus.connecting || TelemetryStatus.connected || null => l10n.liveDataConnecting,
    };

class _Offline extends StatelessWidget {
  const _Offline({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(32, 32, 32, MediaQuery.paddingOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.sensors_off, size: 40, color: AvaTheme.textDim),
              const SizedBox(height: 14),
              Text(text, textAlign: TextAlign.center, style: TextStyle(color: AvaTheme.textDim, fontSize: 14)),
            ],
          ),
        ),
      );
}

/// What the ship is set to: gear, doors, lights. Flying or landed and the power
/// are said elsewhere.
List<String> _facts(AppL10n l10n, LiveShip ship) => [
      if (ship.gear case final gear?)
        switch (gear) {
          GearState.retracted => l10n.liveGearUp,
          GearState.deploying => l10n.liveGearLowering,
          GearState.deployed => l10n.liveGearDown,
          GearState.retracting => l10n.liveGearRaising,
        },
      if (ship.doorsOpen case final open?) open ? l10n.liveDoorsOpen : l10n.liveDoorsClosed,
      if (ship.doorsLocked == true) l10n.liveDoorsLocked,
      if (ship.lightsOn) l10n.liveLightsOn,
    ];

String? _arrival(LiveShip? ship) {
  final seconds = ship?.secondsToArrival;
  return seconds == null ? null : '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

const _digits = [FontFeature.tabularFigures()];

/// The name, what the pilot is doing and the contract; the arrival at the side.
class _Header extends StatelessWidget {
  const _Header({required this.state, required this.focus});

  final LiveState state;
  final LiveFocus focus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final ship = state.ship;
    final scene = focus.scene;
    // Floating beside the ship, the place is what matters.
    final name = scene == LiveScene.onFoot || scene == LiveScene.outside ? state.place?.name : ship?.name;
    final doing = switch (scene) {
      LiveScene.quantum =>
        ship?.destination == null ? l10n.livePillQuantum : l10n.liveQuantumTo(ship!.destination!),
      LiveScene.flying => l10n.liveFlying,
      LiveScene.landed => l10n.liveLanded,
      LiveScene.inShip => l10n.livePillInShip,
      LiveScene.onFoot => l10n.liveOnFoot,
      LiveScene.outside => l10n.liveOutside,
    };
    final contract = state.contract;
    // Under fire the countdown is noise.
    final arrival = focus.combat ? null : _arrival(ship);
    final dim = TextStyle(color: AvaTheme.textDim, fontSize: 13);
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AvaTheme.fieldBorder))),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name ?? l10n.liveNoShip, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  Text(doing, style: TextStyle(color: AvaTheme.accent, fontSize: 14)),
                  Text(
                    contract == null
                        ? l10n.liveNoContract
                        : [
                            contract.title,
                            ?contract.objective,
                            if (contract.minutesLeft case final minutes?) l10n.liveMinutesLeft(minutes),
                          ].join(' · '),
                    style: dim,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    Icon(Icons.sensors, size: 16, color: AvaTheme.ok),
                    Text(l10n.liveDataConnected, style: TextStyle(color: AvaTheme.ok, fontSize: 12)),
                  ],
                ),
                if (arrival != null) ...[
                  const SizedBox(height: 4),
                  Text(l10n.liveArrivesIn, style: dim),
                  Text(
                    arrival,
                    style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w600, fontFeatures: _digits),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Color? _trouble(LiveLevel level) => switch (level) {
      LiveLevel.normal => null,
      LiveLevel.warn => AvaTheme.warn,
      LiveLevel.danger => AvaTheme.danger,
    };

/// A heading over its readings; no box around them.
class _Section extends StatelessWidget {
  const _Section(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(title, style: TextStyle(color: AvaTheme.accent, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 6),
            ...children,
          ],
        ),
      );
}

/// A name and its value in fixed places, with [child] filling the rest.
class _Row extends StatelessWidget {
  const _Row(this.label, this.value, this.child, {this.level = LiveLevel.normal});

  final String label;
  final String value;
  final Widget child;
  final LiveLevel level;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 32),
        child: Row(
          spacing: 10,
          children: [
            SizedBox(width: 92, child: Text(label, style: TextStyle(color: AvaTheme.textDim, fontSize: 13))),
            SizedBox(
              width: 62,
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: _trouble(level) ?? AvaTheme.text,
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  fontFeatures: _digits,
                ),
              ),
            ),
            Expanded(child: child),
          ],
        ),
      );
}

/// A bar with a small line where the reading turns amber.
class _Bar extends StatelessWidget {
  const _Bar(this.percent, this.level, {this.mark, this.height = 10});

  final int? percent;
  final LiveLevel level;
  final int? mark;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height + 6,
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            alignment: Alignment.centerLeft,
            children: [
              LinearProgressIndicator(
                value: ((percent ?? 0) / 100).clamp(0, 1),
                minHeight: height,
                borderRadius: BorderRadius.circular(2),
                color: _trouble(level) ?? AvaTheme.accent,
                backgroundColor: AvaTheme.fieldBorder,
              ),
              if (mark case final mark?)
                Positioned(
                  left: box.maxWidth * mark / 100,
                  child: Container(width: 2, height: height + 6, color: AvaTheme.textDim),
                ),
            ],
          ),
        ),
      );
}

_Row _percentRow(String label, int? percent, LiveLevel level, int mark) =>
    _Row(label, percent == null ? '—' : '$percent%', _Bar(percent, level, mark: mark), level: level);

/// One bar per shield face, under the shields.
class _Faces extends StatelessWidget {
  const _Faces(this.faces);

  /// "80 · 60", as the game's readings are passed on.
  final String faces;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final dim = TextStyle(color: AvaTheme.textDim, fontSize: 11);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 174, child: Text(l10n.liveFacesLabel, style: dim)),
          Expanded(
            child: Row(
              spacing: 4,
              children: [
                for (final face in faces.split(' · '))
                  Expanded(
                    child: Column(
                      children: [
                        _Bar(int.tryParse(face), shieldLevel(int.tryParse(face)), height: 5),
                        Text(face, style: dim.copyWith(color: _trouble(shieldLevel(int.tryParse(face))))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One segment per weapon, lit when ready to fire.
class _Segments extends StatelessWidget {
  const _Segments(this.lit, this.total);

  final int lit;
  final int total;

  @override
  Widget build(BuildContext context) => Row(
        spacing: 3,
        children: [
          for (var i = 0; i < total; i++)
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: i < lit ? AvaTheme.accent : AvaTheme.fieldBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
                child: const SizedBox(height: 10),
              ),
            ),
        ],
      );
}

typedef _Cell = ({String label, String? value, LiveLevel level});

_Cell _cell(String label, String? value, {LiveLevel level = LiveLevel.normal}) =>
    (label: label, value: value, level: level);

/// Values that have no percentage, each under its name, in columns.
class _Cells extends StatelessWidget {
  const _Cells(this.cells);

  final List<_Cell> cells;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: LayoutBuilder(builder: (context, box) {
          final columns = math.max(1, math.min(3, box.maxWidth ~/ 130));
          final width = (box.maxWidth - 8 * (columns - 1)) / columns;
          return Wrap(
            spacing: 8,
            runSpacing: 10,
            children: [
              for (final cell in cells)
                SizedBox(
                  width: width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cell.label, style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
                      Text(cell.value ?? '—', style: TextStyle(color: _trouble(cell.level), fontSize: 14)),
                    ],
                  ),
                ),
            ],
          );
        }),
      );
}

Widget _shipSection(
  AppL10n l10n,
  LiveShip? aboard,
  LastShip? last,
  LiveFocus focus,
  CountermeasureLoad? load,
) {
  if (aboard != null) return _Section(l10n.liveShip, _shipReadings(l10n, aboard, combat: focus.combat, load: load));
  if (last == null) {
    return _Section(l10n.liveShip, [Text(l10n.liveNoShip, style: TextStyle(color: AvaTheme.textDim))]);
  }
  final minutes = DateTime.now().difference(last.at).inMinutes;
  return Opacity(
    opacity: 0.55,
    child: _Section(
      minutes == 0 ? l10n.liveLastShipNow(last.ship.name) : l10n.liveLastShip(last.ship.name, minutes),
      _shipReadings(l10n, last.ship, combat: false, load: null),
    ),
  );
}

List<Widget> _shipReadings(
  AppL10n l10n,
  LiveShip ship, {
  required bool combat,
  required CountermeasureLoad? load,
}) {
  final travelling = ship.quantum == QuantumStatus.travelling;
  final shieldsOff = travelling && (ship.shields ?? 0) == 0;

  // The most seen since boarding is as full as it is known to get.
  Widget countermeasure(String label, int? left, int? most) {
    final full = math.max(most ?? 0, left ?? 0);
    final percent = left == null || full == 0 ? null : (left * 100 / full).round();
    final level = countermeasureLevel(left, full);
    return _Row(label, left == null ? '—' : '$left', _Bar(percent, level), level: level);
  }

  final held = load?.ship == ship.className ? load : null;
  final facts = _facts(l10n, ship);
  return [
    _percentRow(l10n.liveHull, ship.hull, hullLevel(ship.hull), kHullWarn),
    if (ship.poweredOff) ...[
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(l10n.livePoweredOffHint, style: TextStyle(color: AvaTheme.textDim, fontSize: 13)),
      ),
      // The levels from before it was switched off.
      if (ship.hydrogen != null)
        _percentRow(l10n.liveHydrogen, ship.hydrogen, fuelLevel(ship.hydrogen), kFuelWarn),
      if (ship.quantumFuel != null)
        _percentRow(l10n.liveQuantumFuel, ship.quantumFuel, fuelLevel(ship.quantumFuel), kFuelWarn),
    ] else ...[
      if (shieldsOff)
        _Row(l10n.liveShields, l10n.liveShieldsOff, const _Bar(null, LiveLevel.normal))
      else
        _percentRow(l10n.liveShields, ship.shields, shieldLevel(ship.shields), kShieldWarn),
      if (ship.shieldFaces case final faces? when !shieldsOff) _Faces(faces),
      _percentRow(l10n.liveHydrogen, ship.hydrogen, fuelLevel(ship.hydrogen), kFuelWarn),
      _percentRow(l10n.liveQuantumFuel, ship.quantumFuel, fuelLevel(ship.quantumFuel), kFuelWarn),
      _Row(
        l10n.liveWeapons,
        ship.weapons == null ? '—' : l10n.liveOf(ship.weaponsReady ?? 0, ship.weapons!),
        _Segments(ship.weaponsReady ?? 0, ship.weapons ?? 0),
      ),
      if (combat) ...[
        countermeasure(l10n.liveFlares, ship.flares, held?.flares),
        countermeasure(l10n.liveNoise, ship.noise, held?.noise),
      ],
    ],
    _Cells([
      if (!ship.poweredOff && !combat) ...[
        _cell(l10n.liveFlares, ship.flares?.toString(), level: ship.flares == 0 ? LiveLevel.warn : LiveLevel.normal),
        _cell(l10n.liveNoise, ship.noise?.toString(), level: ship.noise == 0 ? LiveLevel.warn : LiveLevel.normal),
      ],
      if (ship.quantum != null && !travelling)
        _cell(l10n.liveQuantumDrive, switch (ship.quantum!) {
          QuantumStatus.off => l10n.liveQuantumOff,
          QuantumStatus.idle => l10n.liveQuantumIdle,
          QuantumStatus.aligning => l10n.liveQuantumAligning,
          QuantumStatus.travelling => l10n.liveQuantumTravelling,
          QuantumStatus.cooldown => l10n.liveQuantumCooldown,
        }),
      if (ship.destination != null && !travelling) _cell(l10n.liveDestination, ship.destination),
    ]),
    if (facts.isNotEmpty) _Cells([_cell(l10n.liveStatus, facts.join(' · '))]),
  ];
}

Widget _youSection(AppL10n l10n, LivePilot pilot) => _Section(l10n.liveYou, [
      _percentRow(l10n.liveHealth, pilot.health, healthLevel(pilot.health), kHealthWarn),
      _percentRow(l10n.liveOxygen, pilot.oxygen, oxygenLevel(pilot.oxygen), kOxygenWarn),
      _percentRow(l10n.liveHunger, pilot.hunger, needLevel(pilot.hunger), kNeedWarn),
      _percentRow(l10n.liveThirst, pilot.thirst, needLevel(pilot.thirst), kNeedWarn),
      _Cells([
        _cell(
          l10n.livePosture,
          switch (pilot.posture) {
            Posture.onFoot => l10n.liveOnFoot,
            Posture.eva => l10n.liveEva,
            Posture.seated => switch (pilot.role) {
                CrewRole.pilot => l10n.livePilotSeat,
                CrewRole.gunner => l10n.liveGunnerSeat,
                CrewRole.crew || null => l10n.liveSeated,
              },
            null => null,
          },
        ),
      ]),
    ]);

Widget _surroundings(AppL10n l10n, LivePlace place, LiveFocus focus, GearRange? rated) {
  final temperature = place.temperature;
  final beyond = focus.alerts.contains(LiveAlert.tooCold) || focus.alerts.contains(LiveAlert.tooHot);
  final exposed = focus.scene == LiveScene.onFoot || focus.scene == LiveScene.outside;
  final radiation = place.radiation;
  final dim = TextStyle(color: AvaTheme.textDim, fontSize: 13);
  return _Section(l10n.liveSurroundings, [
    Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      spacing: 8,
      children: [
        Text(
          temperature == null ? '—' : '$temperature °C',
          style: TextStyle(
            color: beyond ? AvaTheme.danger : AvaTheme.text,
            fontSize: 19,
            fontWeight: FontWeight.w600,
          ),
        ),
        Expanded(child: Text(l10n.liveOutsideTemp, style: dim)),
        if (rated != null) Text(l10n.liveSuitRange(rated.min.round(), rated.max.round()), style: dim),
      ],
    ),
    // Where the temperature sits between the coldest and hottest the suit takes.
    if (temperature != null && rated != null && rated.max > rated.min)
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: SizedBox(
          height: 14,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(height: 8, color: AvaTheme.accent.withValues(alpha: 0.25)),
              Align(
                alignment: Alignment((temperature - rated.min) / (rated.max - rated.min) * 2 - 1, 0).clampAcross(),
                child: Container(width: 3, height: 14, color: beyond ? AvaTheme.danger : AvaTheme.text),
              ),
            ],
          ),
        ),
      ),
    _Cells([
      _cell(l10n.livePlace, [?place.name, ?place.system].join(', ').nullIfEmpty),
      _cell(l10n.liveZone, [if (place.armistice) l10n.liveArmistice, ?place.jurisdiction].join(' · ').nullIfEmpty),
      _cell(
        l10n.liveAir,
        place.breathable == null ? null : (place.breathable! ? l10n.liveBreathable : l10n.liveNotBreathable),
        level: focus.alerts.contains(LiveAlert.noAir) ? LiveLevel.danger : LiveLevel.normal,
      ),
      _cell(l10n.livePressure, place.pressure == null ? null : '${place.pressure!.toStringAsFixed(2)} atm'),
      _cell(l10n.liveGravity, place.gravity == null ? null : '${place.gravity!.toStringAsFixed(2)} g'),
      _cell(l10n.liveRadiation, radiation?.toStringAsFixed(2),
          level: exposed && (radiation ?? 0) > 0 ? LiveLevel.warn : LiveLevel.normal),
    ]),
  ]);
}

/// What is worn, piece by piece, and what it protects against.
Widget _suit(AppL10n l10n, Wearing wearing, {required bool temperatureShown}) {
  final stats = wearing.stats;
  final temperature = stats?.temperature;
  final torso = stats?.protection[BodyArea.torso];
  final radiation = stats?.radiation;
  return _Section(
    [
      l10n.liveSuit,
      if (torso != null) l10n.liveSuitTorso(torso.damage.round()),
      if (radiation != null) l10n.liveSuitRadiation(radiation.capacity.round()),
      // Otherwise it stands beside the outside temperature.
      if (!temperatureShown && temperature != null)
        l10n.liveSuitRange(temperature.min.round(), temperature.max.round()),
    ].join(' · '),
    [
      _Cells([
        for (final slot in BodySlot.values)
          _cell(
            switch (slot) {
              BodySlot.undersuit => l10n.liveUndersuit,
              BodySlot.helmet => l10n.liveHelmet,
              BodySlot.core => l10n.liveCore,
              BodySlot.arms => l10n.liveArms,
              BodySlot.legs => l10n.liveLegs,
              BodySlot.backpack => l10n.liveBackpack,
            },
            !wearing.pieces.containsKey(slot)
                ? null
                : switch (wearing.pieces[slot]) {
                    null => l10n.liveNotWorn,
                    final piece => piece.otherVariant ? l10n.liveOtherVariant(piece.name) : piece.name,
                  },
          ),
      ]),
    ],
  );
}

class _Warnings extends StatelessWidget {
  const _Warnings(this.warnings, this.alerts);

  final Set<LiveWarning> warnings;
  final List<LiveAlert> alerts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final names = [
      for (final warning in LiveWarning.values)
        if (warnings.contains(warning))
          switch (warning) {
            LiveWarning.missile => l10n.liveWarnMissile,
            LiveWarning.incomingFire => l10n.liveWarnFire,
            LiveWarning.proximity => l10n.liveWarnProximity,
            LiveWarning.shields => l10n.liveWarnShields,
            LiveWarning.power => l10n.liveWarnPower,
            LiveWarning.weapons => l10n.liveWarnWeapons,
            LiveWarning.thrusters => l10n.liveWarnThrusters,
            LiveWarning.cooling => l10n.liveWarnCooling,
            LiveWarning.quantumDrive => l10n.liveWarnQuantum,
            LiveWarning.radar => l10n.liveWarnRadar,
          },
      for (final alert in alerts)
        switch (alert) {
          LiveAlert.noAir => l10n.liveAlertNoAir,
          LiveAlert.tooCold => l10n.liveAlertCold,
          LiveAlert.tooHot => l10n.liveAlertHot,
          LiveAlert.oxygenLow => l10n.liveAlertOxygen,
          LiveAlert.healthLow => l10n.liveAlertHealth,
          LiveAlert.refuel => l10n.liveAlertRefuel,
        },
    ];
    final grave = warnings.contains(LiveWarning.missile) ||
        warnings.contains(LiveWarning.incomingFire) ||
        alerts.contains(LiveAlert.oxygenLow) ||
        alerts.contains(LiveAlert.healthLow);
    final color = grave ? AvaTheme.danger : AvaTheme.warn;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(names.join(' · '), style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

extension on Alignment {
  /// Kept inside the track: past its end the marker stays at the end.
  Alignment clampAcross() => Alignment(x.clamp(-1.0, 1.0), y);
}
