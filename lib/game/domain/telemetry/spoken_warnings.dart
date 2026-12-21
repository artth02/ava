/// What A.V.A says on her own about the running game, and when: each problem
/// once, again only after it has been gone for a while. The limits are the
/// Live page's (`live_focus.dart`); the lines and their priorities are
/// `docs/sdk-telemetry-plan.md` 9.7.
library;

import '../loadout/gear_stats.dart';
import 'destination_guide.dart';
import 'game_telemetry.dart';
import 'live_focus.dart';

/// Declared worst first: several at once are said in this order.
enum WarningKey {
  missile,
  noAir,
  incomingFire,
  shields,
  hull,
  oxygen,
  health,
  flares,
  noise,
  tooCold,
  tooHot,
  radiation,
  hydrogen,
  quantumFuel,
  shieldFault,
  powerFault,
  weaponFault,
  thrusterFault,
  coolingFault,
  quantumFault,
  radarFault,
  hunger,
  thirst,
  crimeStat,
  destination,
}

/// [urgent] cuts in over anything; the rest waits for a quiet moment.
typedef SpokenWarning = ({WarningKey key, String line, bool urgent});

const _systemFaults = {
  WarningKey.shieldFault: (LiveWarning.shields, 'Shield fault.'),
  WarningKey.powerFault: (LiveWarning.power, 'Power fault.'),
  WarningKey.weaponFault: (LiveWarning.weapons, 'Weapon fault.'),
  WarningKey.thrusterFault: (LiveWarning.thrusters, 'Thruster fault.'),
  WarningKey.coolingFault: (LiveWarning.cooling, 'Cooling fault.'),
  WarningKey.quantumFault: (LiveWarning.quantumDrive, 'Quantum drive fault.'),
  WarningKey.radarFault: (LiveWarning.radar, 'Radar fault.'),
};

/// What belongs to the ship boarded, and starts over in another.
final _shipKeys = {
  WarningKey.shields,
  WarningKey.hull,
  WarningKey.flares,
  WarningKey.noise,
  WarningKey.hydrogen,
  WarningKey.quantumFuel,
  ..._systemFaults.keys,
};

/// How long a problem must be gone before it is news again.
Duration _clearAfter(WarningKey key) => switch (key) {
      WarningKey.missile => const Duration(seconds: 5),
      WarningKey.incomingFire => const Duration(minutes: 1),
      _ => const Duration(seconds: 30),
    };

/// Level 0 is fine; 1 and 2 are said as they are first reached.
typedef _Reading = ({int level, String line, bool urgent});

class WarningWatch {
  WarningWatch({DateTime Function() now = DateTime.now}) : _now = now;

  final DateTime Function() _now;
  final Map<WarningKey, int> _said = {};
  final Map<WarningKey, DateTime> _clearedAt = {};
  final Set<WarningKey> _active = {};
  String? _ship;
  String? _destination;

  /// Shields charge up from zero when a ship is switched on: they are watched
  /// once they have been up.
  bool _shieldsWereUp = false;

  void reset() {
    _said.clear();
    _clearedAt.clear();
    _active.clear();
    _ship = null;
    _destination = null;
    _shieldsWereUp = false;
  }

  /// Still a problem as of the last [update].
  bool holds(WarningKey key) => _active.contains(key);

  /// What has just become worth saying. [rated] is what the worn armor takes,
  /// [helmetOff] that the log shows no helmet on; [fullFlares] and [fullNoise]
  /// are the most seen since boarding.
  List<SpokenWarning> update(
    LiveState state, {
    GearRange? rated,
    bool helmetOff = false,
    int fullFlares = 0,
    int fullNoise = 0,
    DestinationGuide? destinations,
  }) {
    // A new destination is news again, whatever was said about the last.
    final destination = state.ship?.destination;
    if (destination != _destination) {
      _said.remove(WarningKey.destination);
      _clearedAt.remove(WarningKey.destination);
      _active.remove(WarningKey.destination);
      _destination = destination;
    }
    final ship = state.ship?.className;
    if (ship != null && ship != _ship) {
      for (final key in _shipKeys) {
        _said.remove(key);
        _clearedAt.remove(key);
        _active.remove(key);
      }
      _shieldsWereUp = false;
      _ship = ship;
    }
    final readings = _read(state, rated, helmetOff, fullFlares, fullNoise, destinations);
    final due = <SpokenWarning>[];
    final now = _now();
    for (final key in WarningKey.values) {
      // Not reported: neither a problem nor the end of one.
      final reading = readings[key];
      if (reading == null) continue;
      if (reading.level == 0) {
        _active.remove(key);
        if (_said.containsKey(key)) _clearedAt[key] ??= now;
        continue;
      }
      _active.add(key);
      final cleared = _clearedAt.remove(key);
      if (cleared != null && now.difference(cleared) >= _clearAfter(key)) _said.remove(key);
      if (reading.level > (_said[key] ?? 0)) {
        _said[key] = reading.level;
        due.add((key: key, line: reading.line, urgent: reading.urgent));
      }
    }
    return due;
  }

  static bool _driveBusy(QuantumStatus? q) =>
      q == QuantumStatus.aligning || q == QuantumStatus.travelling || q == QuantumStatus.cooldown;

  Map<WarningKey, _Reading> _read(
      LiveState state, GearRange? rated, bool helmetOff, int fullFlares, int fullNoise, DestinationGuide? destinations) {
    final out = <WarningKey, _Reading>{};
    void add(WarningKey key, int level, String line, {bool urgent = false}) =>
        out[key] = (level: level, line: line, urgent: urgent);
    int below(int value, int warn, int danger) => value < danger ? 2 : (value < warn ? 1 : 0);

    final ship = state.ship;
    final pilot = state.pilot;
    final place = state.place;
    if (ship != null) {
      add(WarningKey.missile, state.warnings.contains(LiveWarning.missile) ? 1 : 0, 'Missile.', urgent: true);
      add(WarningKey.incomingFire, state.warnings.contains(LiveWarning.incomingFire) ? 1 : 0, 'Taking fire.',
          urgent: true);
      if (ship.shields case final shields?) {
        if (shields >= 25) _shieldsWereUp = true;
        if (_shieldsWereUp) {
          add(WarningKey.shields, shields == 0 ? 2 : (shields < 25 ? 1 : 0),
              shields == 0 ? 'Shields down.' : 'Shields at $shields percent.',
              urgent: true);
        }
      }
      if (ship.hull case final hull?) {
        final level = below(hull, kHullWarn, 30);
        add(WarningKey.hull, level, level == 2 ? 'Hull critical.' : 'Hull at $hull percent.', urgent: true);
      }
      void charges(WarningKey key, int? left, int full, String low, String out) {
        if (left == null || full == 0) return;
        add(key, left == 0 ? 2 : (countermeasureLevel(left, full) == LiveLevel.normal ? 0 : 1),
            left == 0 ? out : low);
      }

      charges(WarningKey.flares, ship.flares, fullFlares, 'Flares low.', 'Out of flares.');
      charges(WarningKey.noise, ship.noise, fullNoise, 'Noise low.', 'Out of noise.');
      if (ship.hydrogen case final fuel?) {
        add(WarningKey.hydrogen, below(fuel, kFuelWarn, 10), 'Hydrogen at $fuel percent.');
      }
      if (ship.quantumFuel case final fuel?) {
        add(WarningKey.quantumFuel, below(fuel, kFuelWarn, 10), 'Quantum fuel at $fuel percent.');
      }
      for (final MapEntry(key: key, value: (lamp, line)) in _systemFaults.entries) {
        // The thruster lamp goes major as the drive takes over and again on
        // exit (seen in game, 2026-12-20): not a fault, so unreported until idle.
        if (key == WarningKey.thrusterFault && _driveBusy(ship.quantum)) continue;
        add(key, state.majorFaults.contains(lamp) ? 1 : 0, line);
      }
      // Said while lining up the jump, or once under way if that was missed.
      if (destinations != null && ship.destination != null) {
        final lining = ship.quantum == QuantumStatus.aligning || ship.quantum == QuantumStatus.travelling;
        final said = destinations.lines(ship.destination!,
            fromSystem: place?.system, crimeStat: state.crimeStat, hull: ship.hull);
        add(WarningKey.destination, lining && said.isNotEmpty ? 1 : 0, said.join(' '));
      }
    }

    // Whether what is outside reaches the pilot, not a cabin.
    final exposed = ship == null || pilot?.posture == Posture.eva;
    if (place != null) {
      if (place.breathable case final breathable?) {
        add(WarningKey.noAir, exposed && !breathable && helmetOff ? 1 : 0, 'No air. Helmet.', urgent: true);
      }
      if (place.temperature case final temperature? when rated != null) {
        final degrees = temperature < 0 ? 'minus ${-temperature}' : '$temperature';
        add(WarningKey.tooCold, exposed && temperature < rated.min ? 1 : 0, 'Too cold for your armor: $degrees.');
        add(WarningKey.tooHot, exposed && temperature > rated.max ? 1 : 0, 'Too hot for your armor: $degrees.');
      }
      if (place.radiation case final radiation?) {
        add(WarningKey.radiation, exposed && radiation > 0 ? 1 : 0, 'Radiation here.');
      }
    }

    if (pilot?.oxygen case final oxygen?) {
      final level = below(oxygen, kOxygenWarn, 25);
      add(WarningKey.oxygen, level, level == 2 ? 'Oxygen critical.' : 'Oxygen at $oxygen percent.',
          urgent: level == 2);
    }
    if (pilot?.health case final health?) {
      final level = below(health, kHealthWarn, 30);
      add(WarningKey.health, level, level == 2 ? 'Health critical.' : 'Health at $health percent.',
          urgent: level == 2);
    }
    if (pilot?.hunger case final hunger?) {
      add(WarningKey.hunger, hunger < kNeedWarn ? 1 : 0, 'You need food.');
    }
    if (pilot?.thirst case final thirst?) {
      add(WarningKey.thirst, thirst < kNeedWarn ? 1 : 0, 'You need water.');
    }
    if (state.crimeStat case final crime?) add(WarningKey.crimeStat, crime, 'CrimeStat $crime.');
    return out;
  }
}
