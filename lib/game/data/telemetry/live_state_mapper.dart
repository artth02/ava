import '../../domain/telemetry/game_telemetry.dart';
import 'proto/sc/game/telemetry/v1/api.pb.dart';
import 'proto/sc/game/telemetry/v1/types.pb.dart';

/// Turns frames into [LiveState]. One per connection: the game sends a
/// contract's details once per revision, so the last ones are kept, and so are
/// a ship's fuel levels, which it stops reporting when the ship is off.
class LiveStateMapper {
  ContractDetails? _contract;
  final _fuel = <String, ({int hydrogen, int? quantum})>{};

  LiveState map(TelemetryStreamResponse frame) {
    final actor = frame.hasActor() ? frame.actor : null;
    final ship = frame.vehicle.hasState() ? frame.vehicle.state : null;
    return LiveState(
      ship: ship == null || ship.className.isEmpty ? null : _ship(ship, frame),
      pilot: actor == null ? null : _pilot(actor),
      place: actor == null ? null : _place(actor),
      contract: _mapContract(frame),
      warnings: ship != null && ship.hasAnnunciators()
          ? _warnings(ship.annunciators, above: VehicleAnnunciator_AnnunciatorState.ANNUNCIATOR_STATE_OFF)
          : const {},
      majorFaults: ship != null && ship.hasAnnunciators()
          ? _warnings(ship.annunciators, above: VehicleAnnunciator_AnnunciatorState.ANNUNCIATOR_STATE_MINOR_ON)
          : const {},
      crimeStat: actor != null && actor.hasState() ? actor.state.crimeStat : null,
    );
  }

  LiveShip _ship(VehicleState ship, TelemetryStreamResponse frame) {
    final flight = ship.hasFlight() ? ship.flight : null;
    final read = flight != null && flight.hasInstruments() ? flight.instruments : null;
    // A ship switched off sends zero hydrogen and no quantum reading, whatever
    // its power flags say. A tank really run dry still has the quantum one.
    final dark = read != null && read.hydrogenFuel == 0 && !read.hasQuantumFuel();
    final off = dark || (ship.hasPower() && !ship.power.powerplants);
    final instruments = off ? null : read;
    if (instruments != null) {
      _fuel[ship.className] = (
        hydrogen: _percent(instruments.hydrogenFuel),
        quantum: instruments.hasQuantumFuel() ? _percent(instruments.quantumFuel) : null,
      );
    }
    final fuel = off || instruments != null ? _fuel[ship.className] : null;
    final shields = ship.hasShields() && !off ? ship.shields : null;
    final weapons = frame.hasWeapons() && !off ? frame.weapons : null;
    final quantum = ship.hasQuantumTravel() ? ship.quantumTravel : null;
    int? charges(Countermeasures_CountermeasureType type) {
      final pods = frame.weapons.countermeasures.where((c) => c.type == type);
      return !frame.hasWeapons() || pods.isEmpty ? null : pods.fold<int>(0, (sum, c) => sum + c.amount);
    }

    return (
      name: ship.name.isEmpty ? ship.className : ship.name,
      className: ship.className,
      poweredOff: off,
      landed: flight != null && flight.hasState() ? flight.state.isLanded : null,
      gear: flight != null && flight.state.hasGear() ? _gear(flight.state.gear) : null,
      doorsOpen: switch (ship.hasDoors() ? ship.doors.openState : null) {
        VehicleDoorState_DoorOpenState.DOOR_OPEN_STATE_OPENED => true,
        VehicleDoorState_DoorOpenState.DOOR_OPEN_STATE_CLOSED => false,
        _ => null,
      },
      doorsLocked: switch (ship.hasDoors() ? ship.doors.lockState : null) {
        VehicleDoorState_DoorLockState.DOOR_LOCK_STATE_LOCKED => true,
        VehicleDoorState_DoorLockState.DOOR_LOCK_STATE_UNLOCKED => false,
        _ => null,
      },
      lightsOn: ship.lightsEnabled,
      hull: ship.hasHealth() ? _percent(ship.health) : null,
      shields: shields == null ? null : _percent(shields.level),
      shieldFaces:
          shields == null || shields.faces.length < 2 ? null : shields.faces.map(_percent).join(' · '),
      hydrogen: fuel?.hydrogen,
      quantumFuel: fuel?.quantum,
      weaponsReady: weapons?.weapons.where((w) => w.readyToFire).length,
      weapons: weapons?.weapons.length,
      flares: charges(Countermeasures_CountermeasureType.COUNTERMEASURE_TYPE_DECOY),
      noise: charges(Countermeasures_CountermeasureType.COUNTERMEASURE_TYPE_NOISE),
      quantum: quantum == null ? null : _quantum(quantum.state),
      destination: quantum != null && quantum.hasDestination() ? quantum.destination.displayName : null,
      secondsToArrival: quantum != null && quantum.hasEtaSeconds() ? quantum.etaSeconds.round() : null,
    );
  }

  LivePilot _pilot(ActorFrame actor) {
    final vitals = actor.hasVitals() ? actor.vitals : null;
    int? gauge(bool has, Gauge Function() read) {
      if (!has) return null;
      final value = read();
      return value.max <= 0 ? null : _percent(value.current / value.max);
    }

    return (
      posture: switch (actor.state.locomotion) {
        ActorLocomotionState.ACTOR_LOCOMOTION_STATE_ON_FOOT => Posture.onFoot,
        ActorLocomotionState.ACTOR_LOCOMOTION_STATE_EVA => Posture.eva,
        ActorLocomotionState.ACTOR_LOCOMOTION_STATE_SEATED => Posture.seated,
        _ => null,
      },
      role: switch (actor.state.crewRole) {
        ActorCrewRole.ACTOR_CREW_ROLE_PILOT => CrewRole.pilot,
        ActorCrewRole.ACTOR_CREW_ROLE_GUNNER => CrewRole.gunner,
        ActorCrewRole.ACTOR_CREW_ROLE_CREW => CrewRole.crew,
        _ => null,
      },
      health: gauge(vitals?.hasHealth() ?? false, () => vitals!.health),
      oxygen: gauge(vitals?.hasOxygen() ?? false, () => vitals!.oxygen),
      hunger: gauge(vitals?.hasHunger() ?? false, () => vitals!.hunger),
      thirst: gauge(vitals?.hasThirst() ?? false, () => vitals!.thirst),
    );
  }

  LivePlace _place(ActorFrame actor) {
    final location = actor.state.location;
    final env = actor.hasEnvironment() ? actor.environment : null;
    final vitals = actor.hasVitals() ? actor.vitals : null;
    double two(double value) => (value * 100).roundToDouble() / 100;
    return (
      name: location.hierarchy.isEmpty ? null : location.hierarchy.last.displayName,
      system: location.hierarchy.length < 2 ? null : location.hierarchy.first.displayName,
      jurisdiction: location.hasJurisdiction() ? location.jurisdiction.displayName : null,
      armistice: location.armisticeZone,
      temperature: env?.externalTemperature.round(),
      radiation: env == null ? null : two(env.ambientRadiationRate),
      breathable: env?.breathableAtmosphere,
      pressure: vitals == null ? null : two(vitals.pressure),
      gravity: vitals == null ? null : two(vitals.gravity),
    );
  }

  LiveContract? _mapContract(TelemetryStreamResponse frame) {
    if (!frame.actor.state.hasTrackedContract()) {
      _contract = null;
      return null;
    }
    final tracked = frame.actor.state.trackedContract;
    if (tracked.hasDetails()) _contract = tracked.details;
    final details = _contract;
    if (details == null) return null;
    final left = details.hasEndsAtUnixMs()
        ? details.endsAtUnixMs.toInt() - frame.header.gameTimeUnixMs.toInt()
        : null;
    return (
      title: details.title,
      objective: details.hasCurrentObjective() ? details.currentObjective.text : null,
      minutesLeft: left == null || left < 0 ? null : (left / Duration.millisecondsPerMinute).ceil(),
    );
  }

  static int _percent(double ratio) => (ratio * 100).round();

  static GearState? _gear(VehicleComponentDeploymentState state) => switch (state) {
        VehicleComponentDeploymentState.VEHICLE_COMPONENT_DEPLOYMENT_STATE_RETRACTED => GearState.retracted,
        VehicleComponentDeploymentState.VEHICLE_COMPONENT_DEPLOYMENT_STATE_DEPLOYING => GearState.deploying,
        VehicleComponentDeploymentState.VEHICLE_COMPONENT_DEPLOYMENT_STATE_DEPLOYED => GearState.deployed,
        VehicleComponentDeploymentState.VEHICLE_COMPONENT_DEPLOYMENT_STATE_RETRACTING => GearState.retracting,
        _ => null,
      };

  static QuantumStatus? _quantum(QuantumTravelState state) => switch (state) {
        QuantumTravelState.QUANTUM_TRAVEL_STATE_OFF => QuantumStatus.off,
        QuantumTravelState.QUANTUM_TRAVEL_STATE_IDLE => QuantumStatus.idle,
        QuantumTravelState.QUANTUM_TRAVEL_STATE_ALIGNING => QuantumStatus.aligning,
        QuantumTravelState.QUANTUM_TRAVEL_STATE_TRAVELING => QuantumStatus.travelling,
        QuantumTravelState.QUANTUM_TRAVEL_STATE_COOLDOWN => QuantumStatus.cooldown,
        _ => null,
      };

  /// Every indicator past [above]: flashing or lit counts from "off" up, a
  /// major fault from "minor on" up.
  static Set<LiveWarning> _warnings(VehicleAnnunciator a, {required VehicleAnnunciator_AnnunciatorState above}) {
    final lamps = {
      LiveWarning.missile: a.misl,
      LiveWarning.incomingFire: a.hit,
      LiveWarning.proximity: a.prox,
      LiveWarning.shields: a.shld,
      LiveWarning.power: a.pwr,
      LiveWarning.weapons: a.wpn,
      LiveWarning.thrusters: a.thr,
      LiveWarning.cooling: a.cool,
      LiveWarning.quantumDrive: a.qdrv,
      LiveWarning.radar: a.radr,
    };
    return {
      for (final lamp in lamps.entries)
        if (lamp.value.value > above.value) lamp.key,
    };
  }
}
