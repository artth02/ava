import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/last_ship_provider.dart';
import '../../../../presentation/providers/live_warnings_provider.dart';
import '../../../../presentation/providers/telemetry_providers.dart';
import '../../../../presentation/providers/wearing_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../../presentation/widgets/settings_card.dart';
import '../../../../presentation/widgets/smooth_scroll.dart';
import '../../../domain/loadout/personal_loadout.dart';
import '../../../domain/telemetry/game_telemetry.dart';
import '../../../domain/telemetry/telemetry_link.dart';

/// The Live section: what the running game reports, right now. Read only, and
/// nothing is kept. Unknown is a dash.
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
                _Header(ship: state.ship),
                if (warnings.isNotEmpty) ...[const SizedBox(height: 12), _Warnings(warnings)],
                const SizedBox(height: 12),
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

class _Header extends StatelessWidget {
  const _Header({required this.ship});

  final LiveShip? ship;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final ship = this.ship;
    final facts = ship == null
        ? const <String>[]
        : [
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
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ship?.name ?? l10n.liveNoShip, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              if (facts.isNotEmpty) Text(facts.join(' · '), style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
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

class _Warnings extends StatelessWidget {
  const _Warnings(this.warnings);

  final Set<LiveWarning> warnings;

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
    ];
    final color = warnings.contains(LiveWarning.missile) ? AvaTheme.danger : AvaTheme.warn;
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
            Expanded(child: Text(names.join(' · '), style: TextStyle(color: color, fontSize: 13))),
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
      if (ship.poweredOff)
        Text(l10n.livePoweredOffHint, style: TextStyle(color: AvaTheme.textDim, fontSize: 13))
      else ...[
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
