/// Reading what the running game reports (`docs/sdk-telemetry-plan.md`). Our own
/// small types: nothing of CIG's protocol leaves the data layer. Values are
/// rounded to what is shown, so an unchanged screen means an equal state.
library;

enum GearState { retracted, deploying, deployed, retracting }

enum Posture { onFoot, eva, seated }

enum CrewRole { pilot, gunner, crew }

/// Declared in the order the screen lists them.
enum LiveWarning {
  missile,
  incomingFire,
  proximity,
  shields,
  power,
  weapons,
  thrusters,
  cooling,
  quantumDrive,
  radar,
}

enum QuantumStatus { off, idle, aligning, travelling, cooldown }

/// The ship being controlled. Null is "not known", never a zero.
typedef LiveShip = ({
  String name,
  String className,
  /// The power plant is off: shields and fuel read zero then, so they are not
  /// reported.
  bool poweredOff,
  bool? landed,
  GearState? gear,
  bool? doorsOpen,
  bool? doorsLocked,
  bool lightsOn,
  int? hull,
  int? shields,
  /// Per face, "80 · 60"; null for a single bubble.
  String? shieldFaces,
  int? hydrogen,
  int? quantumFuel,
  int? weaponsReady,
  int? weapons,
  int? flares,
  int? noise,
  QuantumStatus? quantum,
  String? destination,
  int? secondsToArrival,
});

typedef LivePilot = ({
  Posture? posture,
  CrewRole? role,
  int? health,
  int? oxygen,
  int? hunger,
  int? thirst,
});

typedef LivePlace = ({
  /// The innermost place the game names, and the outermost (the system).
  String? name,
  String? system,
  String? jurisdiction,
  bool armistice,
  int? temperature,
  double? radiation,
  bool? breathable,
  double? pressure,
  double? gravity,
});

typedef LiveContract = ({String title, String? objective, int? minutesLeft});

class LiveState {
  const LiveState({
    this.ship,
    this.pilot,
    this.place,
    this.contract,
    this.warnings = const {},
    this.majorFaults = const {},
    this.crimeStat,
  });

  final LiveShip? ship;
  final LivePilot? pilot;
  final LivePlace? place;
  final LiveContract? contract;
  final Set<LiveWarning> warnings;

  /// Those of [warnings] whose lamp shows a major fault, not a minor one.
  final Set<LiveWarning> majorFaults;

  /// As the HUD shows it where the pilot is; 0 when none.
  final int? crimeStat;

  @override
  bool operator ==(Object other) =>
      other is LiveState &&
      other.ship == ship &&
      other.pilot == pilot &&
      other.place == place &&
      other.contract == contract &&
      other.warnings.length == warnings.length &&
      other.warnings.containsAll(warnings) &&
      other.crimeStat == crimeStat &&
      other.majorFaults.length == majorFaults.length &&
      other.majorFaults.containsAll(majorFaults);

  @override
  int get hashCode => Object.hash(ship, pilot, place, contract, Object.hashAllUnordered(warnings),
      Object.hashAllUnordered(majorFaults), crimeStat);
}

enum TelemetryFailureKind {
  /// The passphrase is wrong or was replaced. Never retried.
  refused,

  /// Nothing answers: telemetry is off in the game, or it is still starting.
  unavailable,

  /// The frame number stopped moving.
  frozen,
}

class TelemetryFailure implements Exception {
  const TelemetryFailure(this.kind, [this.detail = '']);

  final TelemetryFailureKind kind;
  final String detail;

  @override
  String toString() => 'TelemetryFailure(${kind.name}${detail.isEmpty ? '' : ': $detail'})';
}

/// The game's telemetry service. Reading only: there is deliberately no way to
/// trigger an action through this.
abstract interface class GameTelemetry {
  /// The state each time it changes, starting with the first frame. Fails with
  /// a [TelemetryFailure]; cancelling closes the connection.
  Stream<LiveState> watch(String passphrase);
}
