import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/last_ship_provider.dart';
import '../../../../presentation/providers/live_warnings_provider.dart';
import '../../../../presentation/providers/telemetry_providers.dart';
import '../../../../presentation/providers/wearing_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../../presentation/widgets/settings_card.dart';
import '../../../../presentation/widgets/smooth_scroll.dart';
import '../../../domain/loadout/gear_stats.dart';
import '../../../domain/loadout/personal_loadout.dart';
import '../../../domain/telemetry/game_telemetry.dart';
import '../../../domain/telemetry/live_focus.dart';
import '../../../domain/telemetry/telemetry_link.dart';

/// Whether "All readings" is open; kept while the app runs.
final liveAllReadingsProvider = StateProvider<bool>((ref) => false);

/// The Live section: what the running game reports, right now. Read only, and
/// nothing is kept. Unknown is a dash.
///
/// Problems first, then the three readings that matter in this situation
/// ([liveFocus]), then one quiet line; every card is under "All readings".
/// Those places don't move, and amber and red mean trouble only.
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
    final rated = wearing?.stats?.temperature;
    final focus = liveFocus(state, warnings, rated: rated);
    final open = ref.watch(liveAllReadingsProvider);
    final quiet = _quiet(l10n, state, focus, last);

    final cards = <Widget>[
      if (state.ship case final ship?) _shipCard(l10n, ship),
      if (last != null) Opacity(opacity: 0.55, child: _lastShipCard(l10n, last)),
      if (state.place case final place?) _placeCard(l10n, place),
      if (state.pilot case final pilot?) _pilotCard(l10n, pilot),
      if (wearing != null) _wearingCard(l10n, wearing),
      _tripCard(l10n, state),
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
                _Header(state: state, scene: focus.scene),
                if (warnings.isNotEmpty || focus.alerts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _Warnings(warnings, focus.alerts),
                ],
                const SizedBox(height: 12),
                _Hero(_readings(l10n, state, focus, rated)),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Padding(padding: const EdgeInsets.only(top: 10), child: _QuietLine(quiet))),
                    const SizedBox(width: 12),
                    TextButton.icon(
                      onPressed: () => ref.read(liveAllReadingsProvider.notifier).state = !open,
                      iconAlignment: IconAlignment.end,
                      icon: Icon(open ? Icons.expand_less : Icons.expand_more, size: 18),
                      label: Text(l10n.liveAllReadings),
                    ),
                  ],
                ),
                if (open) ...[
                  if (state.ship case final ship?) ...[
                    const SizedBox(height: 4),
                    Text(_facts(l10n, ship).join(' · '), style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
                  ],
                  const SizedBox(height: 8),
                  LayoutBuilder(builder: (context, box) {
                    final columns = math.max(1, math.min(3, box.maxWidth ~/ 300));
                    final width = (box.maxWidth - 12 * (columns - 1)) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [for (final card in cards) SizedBox(width: width, child: card)],
                    );
                  }),
                ],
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

/// What the ship is doing, in words: gear, doors, lights, power.
List<String> _facts(AppL10n l10n, LiveShip ship) => [
      if (ship.poweredOff) l10n.livePoweredOff,
      if (ship.landed case final landed?) landed ? l10n.liveLanded : l10n.liveFlying,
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

bool _outOfShip(LiveScene scene) => scene == LiveScene.onFoot || scene == LiveScene.outside;

class _Header extends StatelessWidget {
  const _Header({required this.state, required this.scene});

  final LiveState state;
  final LiveScene scene;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    // Floating beside the ship, the place is what matters.
    final name = _outOfShip(scene) ? state.place?.name : state.ship?.name;
    final pill = switch (scene) {
      LiveScene.quantum => l10n.livePillQuantum,
      LiveScene.flying => l10n.liveFlying,
      LiveScene.landed => l10n.liveLanded,
      LiveScene.inShip => l10n.livePillInShip,
      LiveScene.onFoot => l10n.liveOnFoot,
      LiveScene.outside => l10n.liveOutside,
    };
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(name ?? l10n.liveNoShip, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: AvaTheme.accent),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
                  child: Text(pill, style: TextStyle(color: AvaTheme.accent, fontSize: 12)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Icon(Icons.sensors, size: 16, color: AvaTheme.ok),
        const SizedBox(width: 6),
        Text(l10n.liveDataConnected, style: TextStyle(color: AvaTheme.ok, fontSize: 12)),
      ],
    );
  }
}

Color? _trouble(LiveLevel level) => switch (level) {
      LiveLevel.normal => null,
      LiveLevel.warn => AvaTheme.warn,
      LiveLevel.danger => AvaTheme.danger,
    };

/// One big reading.
typedef _Reading = ({String label, String value, String? sub, int? percent, LiveLevel level, bool lead});

_Reading _reading(String label, String? value, {String? sub, LiveLevel level = LiveLevel.normal, bool lead = false}) =>
    (label: label, value: value ?? '—', sub: sub, percent: null, level: level, lead: lead);

_Reading _gauge(String label, int? percent, LiveLevel level, {String? sub}) =>
    (label: label, value: percent == null ? '—' : '$percent%', sub: sub, percent: percent, level: level, lead: false);

String? _arrival(LiveShip? ship) {
  final seconds = ship?.secondsToArrival;
  return seconds == null ? null : '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// The three readings that matter now.
List<_Reading> _readings(AppL10n l10n, LiveState state, LiveFocus focus, GearRange? rated) {
  final ship = state.ship;
  final pilot = state.pilot;
  final hull = _gauge(l10n.liveHull, ship?.hull, hullLevel(ship?.hull));
  final shields = _gauge(l10n.liveShields, ship?.shields, shieldLevel(ship?.shields),
      sub: ship?.shieldFaces == null ? null : l10n.liveFaces(ship!.shieldFaces!));
  final hydrogen = _gauge(l10n.liveHydrogen, ship?.hydrogen, fuelLevel(ship?.hydrogen));
  final quantumFuel = _gauge(l10n.liveQuantumFuel, ship?.quantumFuel, fuelLevel(ship?.quantumFuel));

  if (focus.combat) {
    final flares = ship?.flares;
    final noise = ship?.noise;
    return [
      shields,
      hull,
      _reading(
        l10n.liveCountermeasures,
        flares == null && noise == null ? null : '${flares ?? '—'} · ${noise ?? '—'}',
        sub: ship?.weapons == null ? null : l10n.liveWeaponsSub(ship!.weaponsReady ?? 0, ship.weapons!),
        level: flares == 0 ? LiveLevel.warn : LiveLevel.normal,
      ),
    ];
  }
  switch (focus.scene) {
    case LiveScene.quantum:
      return [
        _reading(l10n.liveArrivesIn, _arrival(ship), sub: ship?.destination, lead: true),
        quantumFuel,
        hull,
      ];
    case LiveScene.flying || LiveScene.inShip:
      return [shields, hull, hydrogen];
    case LiveScene.landed:
      return [hydrogen, quantumFuel, hull];
    case LiveScene.onFoot || LiveScene.outside:
      final temperature = state.place?.temperature;
      return [
        _gauge(l10n.liveOxygen, pilot?.oxygen, oxygenLevel(pilot?.oxygen)),
        _gauge(l10n.liveHealth, pilot?.health, healthLevel(pilot?.health)),
        _reading(
          l10n.liveTemperature,
          temperature == null ? null : '$temperature °C',
          sub: rated == null ? null : l10n.liveSuitRated(rated.min.round(), rated.max.round()),
          level: focus.alerts.contains(LiveAlert.tooCold) || focus.alerts.contains(LiveAlert.tooHot)
              ? LiveLevel.danger
              : LiveLevel.normal,
        ),
      ];
  }
}

class _Hero extends StatelessWidget {
  const _Hero(this.readings);

  final List<_Reading> readings;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final tiles = [for (final reading in readings) _Tile(reading)];
        if (box.maxWidth < 480) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: tiles,
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [for (final tile in tiles) Expanded(child: tile)],
          ),
        );
      });
}

class _Tile extends StatelessWidget {
  const _Tile(this.reading);

  final _Reading reading;

  @override
  Widget build(BuildContext context) {
    final trouble = _trouble(reading.level);
    final edge = trouble ?? (reading.lead ? AvaTheme.accent : Colors.white.withValues(alpha: 0.06));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AvaTheme.surfaceHi,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: edge),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(reading.label, style: TextStyle(color: AvaTheme.textDim, fontSize: 13)),
            Text(
              reading.value,
              style: TextStyle(
                color: trouble ?? AvaTheme.text,
                fontSize: 36,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (reading.percent case final percent?) ...[
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: (percent / 100).clamp(0, 1),
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
                color: trouble ?? AvaTheme.accent,
                backgroundColor: AvaTheme.fieldBorder,
              ),
            ],
            if (reading.sub case final sub?) ...[
              const SizedBox(height: 6),
              Text(sub, style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}

typedef _Quiet = ({String text, LiveLevel level});

/// Everything else worth a glance, in one line. A vital in trouble shows in
/// every scene.
List<_Quiet> _quiet(AppL10n l10n, LiveState state, LiveFocus focus, LastShip? last) {
  final ship = state.ship;
  final pilot = state.pilot;
  final place = state.place;
  final items = <_Quiet>[];
  void say(String? text, [LiveLevel level = LiveLevel.normal]) {
    if (text != null) items.add((text: text, level: level));
  }

  void percent(String label, int? amount, LiveLevel level) {
    if (amount != null) say('$label $amount%', level);
  }

  void need(String label, int? amount, {bool always = false}) {
    if (always || needLevel(amount) != LiveLevel.normal) percent(label, amount, needLevel(amount));
  }

  void health() => percent(l10n.liveHealth, pilot?.health, healthLevel(pilot?.health));
  void needs({bool always = true}) {
    need(l10n.liveHunger, pilot?.hunger, always: always);
    need(l10n.liveThirst, pilot?.thirst, always: always);
  }

  // Outside, oxygen and health are big readings already.
  if (!focus.combat && _outOfShip(focus.scene)) {
    final radiation = place?.radiation;
    if (radiation != null) {
      say('${l10n.liveRadiation} ${radiation.toStringAsFixed(2)}',
          radiation > 0 ? LiveLevel.warn : LiveLevel.normal);
    }
    if (place?.gravity case final gravity?) say('${l10n.liveGravity} ${gravity.toStringAsFixed(2)} g');
    final away = ship ?? last?.ship;
    if (away != null) {
      say(
        [
          if (ship != null)
            away.name
          else if (DateTime.now().difference(last!.at).inMinutes case final minutes)
            minutes == 0 ? l10n.liveLastShipNow(away.name) : l10n.liveLastShip(away.name, minutes),
          if (away.hull != null) '${l10n.liveHull} ${away.hull}%',
        ].join(', '),
        hullLevel(away.hull),
      );
    }
    needs();
    return items;
  }

  // Oxygen is only worth a word in a ship when it runs low.
  if (oxygenLevel(pilot?.oxygen) != LiveLevel.normal) {
    percent(l10n.liveOxygen, pilot?.oxygen, oxygenLevel(pilot?.oxygen));
  }
  if (focus.combat) {
    health();
    percent(l10n.liveHydrogen, ship?.hydrogen, fuelLevel(ship?.hydrogen));
    percent(l10n.liveQuantumFuel, ship?.quantumFuel, fuelLevel(ship?.quantumFuel));
    needs(always: false);
  } else if (focus.scene == LiveScene.quantum) {
    say(l10n.liveShieldsOffQuantum);
    percent(l10n.liveHydrogen, ship?.hydrogen, fuelLevel(ship?.hydrogen));
    health();
    needs();
  } else if (ship != null) {
    if (ship.poweredOff) say(l10n.livePoweredOffHint);
    // The pill already says flying or landed.
    for (final fact in _facts(l10n, ship)) {
      if (fact != l10n.liveFlying && fact != l10n.liveLanded) say(fact);
    }
    if (focus.scene != LiveScene.landed) {
      percent(l10n.liveQuantumFuel, ship.quantumFuel, fuelLevel(ship.quantumFuel));
    }
    health();
    needs();
  }
  return items;
}

class _QuietLine extends StatelessWidget {
  const _QuietLine(this.items);

  final List<_Quiet> items;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(
          children: [
            for (final (index, item) in items.indexed) ...[
              if (index > 0) const TextSpan(text: ' · '),
              TextSpan(text: item.text, style: TextStyle(color: _trouble(item.level))),
            ],
          ],
        ),
        style: TextStyle(color: AvaTheme.textDim, fontSize: 13),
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

/// A label and its value; [percent] adds a bar under them.
class _Line extends StatelessWidget {
  const _Line(this.label, this.value) : percent = null;

  const _Line.percent(this.label, int? amount)
      : value = amount == null ? null : '$amount%',
        percent = amount;

  final String label;
  final String? value;
  final int? percent;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: AvaTheme.textDim, fontSize: 13)),
              const SizedBox(width: 12),
              Expanded(child: Text(value ?? '—', textAlign: TextAlign.right, style: const TextStyle(fontSize: 13))),
            ],
          ),
          if (percent case final percent?) ...[
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: (percent / 100).clamp(0, 1),
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
              color: AvaTheme.accent,
              backgroundColor: AvaTheme.fieldBorder,
            ),
          ],
        ],
      );
}

Widget _card(String label, List<Widget> lines) => SettingsCard(label: label, gap: 7, children: lines);

Widget _lastShipCard(AppL10n l10n, LastShip last) {
  final minutes = DateTime.now().difference(last.at).inMinutes;
  return _shipCard(l10n, last.ship,
      label: minutes == 0 ? l10n.liveLastShipNow(last.ship.name) : l10n.liveLastShip(last.ship.name, minutes));
}

Widget _shipCard(AppL10n l10n, LiveShip ship, {String? label}) => _card(label ?? l10n.liveShip, [
      _Line.percent(l10n.liveHull, ship.hull),
      if (ship.poweredOff) ...[
        Text(l10n.livePoweredOffHint, style: TextStyle(color: AvaTheme.textDim, fontSize: 13)),
        // The levels from before it was switched off.
        if (ship.hydrogen != null) _Line.percent(l10n.liveHydrogen, ship.hydrogen),
        if (ship.quantumFuel != null) _Line.percent(l10n.liveQuantumFuel, ship.quantumFuel),
      ] else ...[
        _Line.percent(l10n.liveShields, ship.shields),
        if (ship.shieldFaces case final faces?) _Line(l10n.liveShieldFaces, faces),
        _Line.percent(l10n.liveHydrogen, ship.hydrogen),
        _Line.percent(l10n.liveQuantumFuel, ship.quantumFuel),
        _Line(l10n.liveWeaponsReady,
            ship.weapons == null ? null : l10n.liveOf(ship.weaponsReady ?? 0, ship.weapons!)),
        _Line(l10n.liveCountermeasures,
            ship.flares == null && ship.noise == null ? null : '${ship.flares ?? '—'} · ${ship.noise ?? '—'}'),
      ],
    ]);

Widget _placeCard(AppL10n l10n, LivePlace place) => _card(l10n.liveWhere, [
      _Line(l10n.livePlace, [?place.name, ?place.system].join(', ').nullIfEmpty),
      _Line(l10n.liveZone,
          [if (place.armistice) l10n.liveArmistice, ?place.jurisdiction].join(' · ').nullIfEmpty),
      _Line(l10n.liveTemperature, place.temperature == null ? null : '${place.temperature} °C'),
      _Line(l10n.liveAir,
          place.breathable == null ? null : (place.breathable! ? l10n.liveBreathable : l10n.liveNotBreathable)),
      _Line(l10n.livePressure, place.pressure == null ? null : '${place.pressure!.toStringAsFixed(2)} atm'),
      _Line(l10n.liveGravity, place.gravity == null ? null : '${place.gravity!.toStringAsFixed(2)} g'),
      _Line(l10n.liveRadiation, place.radiation?.toStringAsFixed(2)),
    ]);

Widget _pilotCard(AppL10n l10n, LivePilot pilot) => _card(l10n.liveYou, [
      _Line.percent(l10n.liveHealth, pilot.health),
      _Line.percent(l10n.liveOxygen, pilot.oxygen),
      _Line(l10n.liveHunger, pilot.hunger == null ? null : '${pilot.hunger}%'),
      _Line(l10n.liveThirst, pilot.thirst == null ? null : '${pilot.thirst}%'),
      _Line(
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
    ]);

Widget _wearingCard(AppL10n l10n, Wearing wearing) {
  final stats = wearing.stats;
  final temperature = stats?.temperature;
  final core = stats?.protection[BodyArea.torso];
  return _card(l10n.liveWearing, [
    for (final slot in BodySlot.values)
      _Line(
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
    _Line(l10n.liveArmorTemperature,
        temperature == null ? null : l10n.liveDegrees(temperature.min.round(), temperature.max.round())),
    _Line(l10n.liveArmorRadiation, stats?.radiation?.capacity.round().toString()),
    _Line(l10n.liveArmorDamage, core == null ? null : '${core.damage.round()}%'),
  ]);
}

Widget _tripCard(AppL10n l10n, LiveState state) {
  final ship = state.ship;
  final seconds = ship?.secondsToArrival;
  return _card(l10n.liveTrip, [
    _Line(
      l10n.liveQuantumDrive,
      switch (ship?.quantum) {
        QuantumStatus.off => l10n.liveQuantumOff,
        QuantumStatus.idle => l10n.liveQuantumIdle,
        QuantumStatus.aligning => l10n.liveQuantumAligning,
        QuantumStatus.travelling => l10n.liveQuantumTravelling,
        QuantumStatus.cooldown => l10n.liveQuantumCooldown,
        null => null,
      },
    ),
    _Line(l10n.liveDestination, ship?.destination),
    _Line(l10n.liveArrivesIn,
        seconds == null ? null : '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}'),
    _Line(l10n.liveContract, state.contract?.title),
    _Line(l10n.liveObjective, state.contract?.objective),
    _Line(l10n.liveTimeLeft,
        state.contract?.minutesLeft == null ? null : l10n.liveMinutes(state.contract!.minutesLeft!)),
  ]);
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
