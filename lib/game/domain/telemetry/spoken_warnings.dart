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
  tripLength,
  arriving,
}

/// How a warning should sound, by what is going on (a persona words each
/// tone; the standard line ignores it).
enum WarningTone {
  /// Nothing else is happening: parked, idle, on foot and safe.
  calm,

  /// Busy, or a serious problem with no one shooting: short, no joking.
  concerned,

  /// Urgent, or a missile or fire in the last [kThreatWindow]: an order.
  sharp,
}

/// How long after a missile or incoming fire everything is said sharply.
const Duration kThreatWindow = Duration(seconds: 20);

/// [urgent] cuts in over anything; the rest waits for a quiet moment.
/// [level] is how bad (1 or 2), [args] what a persona's line may mention
/// ("n", "fuel", "system", "word": the same facts [line] says).
typedef SpokenWarning = ({
  WarningKey key,
  String line,
  bool urgent,
  int level,
  WarningTone tone,
  Map<String, String> args,
});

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
      // Each jump is its own trip: news again as soon as the last one ended.
      WarningKey.tripLength || WarningKey.arriving => const Duration(seconds: 1),
      _ => const Duration(seconds: 30),
    };

/// A quantum trip longer than this is announced when it starts.
const int kTripAnnounceSeconds = 30;

/// A trip longer than this also gets a call when it is nearly over.
const int kTripArrivalCallSeconds = 60;

/// The call is made when this many seconds or fewer remain.
const int kArrivalCallAt = 10;

/// "2 minutes" or "45 seconds": a minute and over is rounded to whole minutes.
String tripTimeWords(int seconds) {
  if (seconds < 60) return '$seconds ${seconds == 1 ? 'second' : 'seconds'}';
  final minutes = (seconds / 60).round();
  return '$minutes ${minutes == 1 ? 'minute' : 'minutes'}';
}

/// Level 0 is fine; 1 and 2 are said as they are first reached.
typedef _Reading = ({int level, String line, bool urgent, Map<String, String> args});

class WarningWatch {
  WarningWatch({DateTime Function() now = DateTime.now}) : _now = now;

  final DateTime Function() _now;
  final Map<WarningKey, int> _said = {};
  final Map<WarningKey, DateTime> _clearedAt = {};
  final Set<WarningKey> _active = {};
  String? _ship;
  String? _destination;

  /// The time a quantum trip showed when it began; null between trips.
  int? _tripSeconds;

  /// When a missile or incoming fire was last seen.
  DateTime? _threatAt;

  /// Shields charge up from zero when a ship is switched on: they are watched
  /// once they have been up.
  bool _shieldsWereUp = false;

  void reset() {
    _said.clear();
    _clearedAt.clear();
    _active.clear();
    _ship = null;
    _destination = null;
    _tripSeconds = null;
    _threatAt = null;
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
    if ((readings[WarningKey.missile]?.level ?? 0) > 0 || (readings[WarningKey.incomingFire]?.level ?? 0) > 0) {
      _threatAt = now;
    }
    final threatened = _threatAt != null && now.difference(_threatAt!) < kThreatWindow;
    // Idle: no ship, or one parked or switched off.
    final aboard = state.ship;
    final idle = aboard == null || aboard.landed == true || aboard.poweredOff;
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
        due.add((
          key: key,
          line: reading.line,
          urgent: reading.urgent,
          level: reading.level,
          tone: _toneOf(key, reading, threatened: threatened, idle: idle),
          args: reading.args,
        ));
      }
    }
    return due;
  }

  /// Sharp for what is an order whatever else is going on, and for anything
  /// critical in flight or while under fire; concerned when busy or serious;
  /// calm otherwise. [_Reading.urgent] is how it is delivered (cutting in),
  /// not how it sounds: a hull at 55 percent cuts in but is no shout.
  static WarningTone _toneOf(WarningKey key, _Reading reading, {required bool threatened, required bool idle}) {
    const orders = {WarningKey.missile, WarningKey.incomingFire, WarningKey.noAir};
    // A trip's times are news, not trouble: calm unless someone is shooting.
    if (key == WarningKey.tripLength || key == WarningKey.arriving) {
      return threatened ? WarningTone.concerned : WarningTone.calm;
    }
    if (threatened || orders.contains(key) || (reading.urgent && reading.level >= 2 && !idle)) {
      return WarningTone.sharp;
    }
    return reading.level >= 2 || !idle ? WarningTone.concerned : WarningTone.calm;
  }

  /// How long a quantum trip takes, said as it starts when over
  /// [kTripAnnounceSeconds]; and, for one over [kTripArrivalCallSeconds], the
  /// seconds left once [kArrivalCallAt] is reached. The time the trip first
  /// shows is its length: a trip never seen from its start is judged on that.
  void _readTrip(
    LiveShip ship,
    void Function(WarningKey, int, String, {bool urgent, Map<String, String> args}) add,
  ) {
    final seconds = ship.secondsToArrival;
    if (ship.quantum != QuantumStatus.travelling) {
      _tripSeconds = null;
      add(WarningKey.tripLength, 0, '');
      add(WarningKey.arriving, 0, '');
      return;
    }
    if (seconds == null || seconds <= 0) return;
    final total = _tripSeconds ??= seconds;
    final place = ship.destination;
    add(WarningKey.tripLength, total > kTripAnnounceSeconds ? 1 : 0,
        'ETA ${tripTimeWords(total)}${place == null ? '' : ' to $place'}.',
        args: {'time': tripTimeWords(total), 'place': ?place});
    final calling = total > kTripArrivalCallSeconds && seconds <= kArrivalCallAt;
    add(WarningKey.arriving, calling ? 1 : 0, 'Arriving in ${tripTimeWords(seconds)}.',
        urgent: true, args: {'n': '$seconds', 'time': tripTimeWords(seconds)});
  }

  static bool _driveBusy(QuantumStatus? q) =>
      q == QuantumStatus.aligning || q == QuantumStatus.travelling || q == QuantumStatus.cooldown;

  Map<WarningKey, _Reading> _read(
      LiveState state, GearRange? rated, bool helmetOff, int fullFlares, int fullNoise, DestinationGuide? destinations) {
    final out = <WarningKey, _Reading>{};
    void add(WarningKey key, int level, String line, {bool urgent = false, Map<String, String> args = const {}}) =>
        out[key] = (level: level, line: line, urgent: urgent, args: args);
    int below(int value, int warn, int danger) => value < danger ? 2 : (value < warn ? 1 : 0);

    final ship = state.ship;
    final pilot = state.pilot;
    final place = state.place;
    if (ship != null) {
      add(WarningKey.missile, state.warnings.contains(LiveWarning.missile) ? 1 : 0, 'Missile.', urgent: true);
      add(WarningKey.incomingFire, state.warnings.contains(LiveWarning.incomingFire) ? 1 : 0, 'Taking fire.',
          urgent: true);
      // Switched off, they start again from zero.
      if (ship.poweredOff) _shieldsWereUp = false;
      if (ship.shields case final shields?) {
        // The drive takes the shields down for the trip: not damage, and
        // they are charging from nothing on the way out.
        if (ship.quantum == QuantumStatus.travelling) {
          _shieldsWereUp = false;
        } else if (shields >= 25) {
          _shieldsWereUp = true;
        }
        if (_shieldsWereUp) {
          add(WarningKey.shields, shields == 0 ? 2 : (shields < 25 ? 1 : 0),
              shields == 0 ? 'Shields down.' : 'Shields at $shields percent.',
              urgent: true,
              args: {'n': '$shields'});
        }
      }
      if (ship.hull case final hull?) {
        final level = below(hull, kHullWarn, 30);
        add(WarningKey.hull, level, level == 2 ? 'Hull critical.' : 'Hull at $hull percent.',
            urgent: true, args: {'n': '$hull'});
      }
      void charges(WarningKey key, int? left, int full, String low, String out) {
        if (left == null || full == 0) return;
        add(key, left == 0 ? 2 : (countermeasureLevel(left, full) == LiveLevel.normal ? 0 : 1),
            left == 0 ? out : low);
      }

      charges(WarningKey.flares, ship.flares, fullFlares, 'Flares low.', 'Out of flares.');
      charges(WarningKey.noise, ship.noise, fullNoise, 'Noise low.', 'Out of noise.');
      if (ship.hydrogen case final fuel?) {
        add(WarningKey.hydrogen, below(fuel, kFuelWarn, 10), 'Hydrogen at $fuel percent.',
            args: {'n': '$fuel', 'fuel': 'hydrogen'});
      }
      if (ship.quantumFuel case final fuel?) {
        add(WarningKey.quantumFuel, below(fuel, kFuelWarn, 10), 'Quantum fuel at $fuel percent.',
            args: {'n': '$fuel', 'fuel': 'quantum fuel'});
      }
      for (final MapEntry(key: key, value: (lamp, line)) in _systemFaults.entries) {
        // The thruster lamp goes major as the drive takes over and again on
        // exit (seen in game, 2026-12-20): not a fault, so unreported until idle.
        if (key == WarningKey.thrusterFault && _driveBusy(ship.quantum)) continue;
        add(key, state.majorFaults.contains(lamp) ? 1 : 0, line,
            args: {'system': line.substring(0, line.length - ' fault.'.length).toLowerCase()});
      }
      // Said while lining up the jump, or once under way if that was missed.
      if (destinations != null && ship.destination != null) {
        final lining = ship.quantum == QuantumStatus.aligning || ship.quantum == QuantumStatus.travelling;
        final said = destinations.lines(ship.destination!,
            fromSystem: place?.system, crimeStat: state.crimeStat, hull: ship.hull);
        add(WarningKey.destination, lining && said.isNotEmpty ? 1 : 0, said.join(' '));
      }
      _readTrip(ship, add);
    }

    // Whether what is outside reaches the pilot, not a cabin.
    final exposed = ship == null || pilot?.posture == Posture.eva;
    if (place != null) {
      if (place.breathable case final breathable?) {
        add(WarningKey.noAir, exposed && !breathable && helmetOff ? 1 : 0, 'No air. Helmet.', urgent: true);
      }
      if (place.temperature case final temperature? when rated != null) {
        final degrees = temperature < 0 ? 'minus ${-temperature}' : '$temperature';
        add(WarningKey.tooCold, exposed && temperature > kVacuumCelsius && temperature < rated.min ? 1 : 0, 'Too cold for your armor: $degrees.',
            args: {'n': degrees, 'word': 'cold'});
        add(WarningKey.tooHot, exposed && temperature > rated.max ? 1 : 0, 'Too hot for your armor: $degrees.',
            args: {'n': degrees, 'word': 'hot'});
      }
      if (place.radiation case final radiation?) {
        add(WarningKey.radiation, exposed && radiation > 0 ? 1 : 0, 'Radiation here.');
      }
    }

    if (pilot?.oxygen case final oxygen?) {
      final level = below(oxygen, kOxygenWarn, 25);
      add(WarningKey.oxygen, level, level == 2 ? 'Oxygen critical.' : 'Oxygen at $oxygen percent.',
          urgent: level == 2, args: {'n': '$oxygen'});
    }
    if (pilot?.health case final health?) {
      final level = below(health, kHealthWarn, 30);
      add(WarningKey.health, level, level == 2 ? 'Health critical.' : 'Health at $health percent.',
          urgent: level == 2, args: {'n': '$health'});
    }
    if (pilot?.hunger case final hunger?) {
      add(WarningKey.hunger, hunger < kNeedWarn ? 1 : 0, 'You need food.');
    }
    if (pilot?.thirst case final thirst?) {
      add(WarningKey.thirst, thirst < kNeedWarn ? 1 : 0, 'You need water.');
    }
    if (state.crimeStat case final crime?) {
      add(WarningKey.crimeStat, crime, 'CrimeStat $crime.', args: {'n': '$crime'});
    }
    return out;
  }
}
