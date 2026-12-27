/// What the pilot switches on and off under "Spoken warnings": a warning, or
/// the few that are said alike. Every [WarningKey] belongs to exactly one.
library;

import 'spoken_warnings.dart';

enum WarningGroup { ship, pilot, surroundings }

enum WarningKind {
  missile(WarningGroup.ship, {WarningKey.missile}, 'Missile.', urgent: true),
  takingFire(WarningGroup.ship, {WarningKey.incomingFire}, 'Taking fire.', urgent: true),
  shields(WarningGroup.ship, {WarningKey.shields}, 'Shields at 20 percent.', urgent: true),
  hull(WarningGroup.ship, {WarningKey.hull}, 'Hull at 55 percent.', urgent: true),
  countermeasures(WarningGroup.ship, {WarningKey.flares, WarningKey.noise}, 'Flares low.'),
  fuel(WarningGroup.ship, {WarningKey.hydrogen, WarningKey.quantumFuel}, 'Hydrogen at 24 percent.'),
  systemFaults(
    WarningGroup.ship,
    {
      WarningKey.shieldFault,
      WarningKey.powerFault,
      WarningKey.weaponFault,
      WarningKey.thrusterFault,
      WarningKey.coolingFault,
      WarningKey.quantumFault,
      WarningKey.radarFault,
    },
    'Cooling fault.',
  ),
  trip(WarningGroup.ship, {WarningKey.tripLength, WarningKey.arriving}, 'ETA 2 minutes to Crusader.'),
  noAir(WarningGroup.pilot, {WarningKey.noAir}, 'No air. Helmet.', urgent: true),
  oxygen(WarningGroup.pilot, {WarningKey.oxygen}, 'Oxygen at 45 percent.'),
  health(WarningGroup.pilot, {WarningKey.health}, 'Health at 55 percent.'),
  needs(WarningGroup.pilot, {WarningKey.hunger, WarningKey.thirst}, 'You need water.'),
  crimeStat(WarningGroup.pilot, {WarningKey.crimeStat}, 'CrimeStat 2.'),
  weather(
    WarningGroup.surroundings,
    {WarningKey.tooCold, WarningKey.tooHot},
    'Too cold for your armor: minus 80.',
  ),
  radiation(WarningGroup.surroundings, {WarningKey.radiation}, 'Radiation here.'),
  destination(
    WarningGroup.surroundings,
    {WarningKey.destination},
    'Ruin Station is Rough & Ready territory.',
  );

  const WarningKind(this.group, this.keys, this.sample, {this.urgent = false});

  final WarningGroup group;
  final Set<WarningKey> keys;

  /// A line of what is said, to hear it.
  final String sample;

  /// Said at once, over anything (the "Now" of the plan).
  final bool urgent;

  /// The kind [key] is switched with. A key no kind holds fails loudly: it
  /// would be a warning with no switch.
  static WarningKind of(WarningKey key) => values.firstWhere(
        (kind) => kind.keys.contains(key),
        orElse: () => throw StateError('No warning kind holds $key'),
      );

  static List<WarningKind> inGroup(WarningGroup group) => [
        for (final kind in values)
          if (kind.group == group) kind,
      ];
}
