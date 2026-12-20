/// The read-only telemetry probe (stage 1 of `docs/sdk-telemetry-plan.md`):
/// what it prints, what it saves and how it talks to the game. It calls
/// `ListTriggerableActions` and `TelemetryStream` only, never
/// `TriggerGameAction`, and never reads the player's name.
library;

import 'dart:async';

import 'package:ava/game/data/telemetry/proto/sc/game/telemetry/v1/api.pbgrpc.dart';
import 'package:ava/game/data/telemetry/proto/sc/game/telemetry/v1/types.pb.dart';
import 'package:grpc/grpc.dart';

const int kTelemetryPort = 2942;

/// Turns frames into printed changes and collects the report. The report holds
/// ids, names of ships, places and actions, and the conditions seen: no player
/// name, credits, contract or shard.
class ProbeSession {
  static const int _kDecodeSample = 100;
  static const int _kMaxConditions = 500;

  final Map<String, String> _shown = {};
  final Map<String, String> _ships = {};
  final Map<String, String> _places = {};
  final Map<String, String> _jurisdictions = {};
  final Map<String, Map<String, Object>> _conditions = {};
  final Set<String> _events = {};
  final Set<String> _seen = {};
  List<Map<String, Object>> _actions = const [];
  int _frames = 0;
  int _bytes = 0;
  int _samples = 0;
  int _decodeMicros = 0;

  int get frames => _frames;

  void actions(Iterable<TriggerableAction> actions) {
    _actions = [
      for (final a in actions) {'name': a.actionName, 'category': a.category, 'holdable': a.holdable},
    ]..sort((a, b) => (a['name']! as String).compareTo(b['name']! as String));
  }

  /// The lines to print for [frame]: only what changed since the last one.
  List<String> onFrame(TelemetryStreamResponse frame) {
    _measure(frame);
    final now = _describe(frame);
    _collect(frame, now);
    final lines = <String>[
      for (final e in now.entries)
        if (_shown[e.key] != e.value) '${e.key}: ${e.value}',
      for (final key in _shown.keys)
        if (!now.containsKey(key)) '$key: -',
      for (final event in frame.events.events) 'event: ${_short(event.type.name, 'GAME_EVENT_TYPE_')}',
    ];
    _shown
      ..clear()
      ..addAll(now);
    return lines;
  }

  Map<String, Object> report() => {
    'schema': 'sc.game.telemetry.v1',
    'actions': _actions,
    'ships': _ships,
    'places': _places,
    'jurisdictions': _jurisdictions,
    'conditions': _conditions.values.toList(),
    'events': _events.toList()..sort(),
    'values_seen': _seen.toList()..sort(),
    'frames': {
      'count': _frames,
      'average_bytes': _frames == 0 ? 0 : _bytes ~/ _frames,
      'average_decode_micros': _samples == 0 ? 0 : _decodeMicros ~/ _samples,
    },
  };

  void _measure(TelemetryStreamResponse frame) {
    final bytes = frame.writeToBuffer();
    _bytes += bytes.length;
    if (_frames++ % _kDecodeSample != 0) return;
    final watch = Stopwatch()..start();
    TelemetryStreamResponse.fromBuffer(bytes);
    _decodeMicros += watch.elapsedMicroseconds;
    _samples++;
  }

  void _collect(TelemetryStreamResponse frame, Map<String, String> now) {
    _seen.addAll(now.keys);
    for (final event in frame.events.events) {
      _events.add(_short(event.type.name, 'GAME_EVENT_TYPE_'));
    }
    final vehicle = frame.vehicle.state;
    if (vehicle.className.isNotEmpty) _ships[vehicle.className] = vehicle.name;
    if (!frame.hasActor()) return;
    final location = frame.actor.state.location;
    for (final place in location.hierarchy) {
      _places[place.id] = place.displayName;
    }
    if (location.hasJurisdiction()) {
      _jurisdictions[location.jurisdiction.id] = location.jurisdiction.displayName;
    }
    if (!frame.actor.hasEnvironment() || _conditions.length >= _kMaxConditions) return;
    // One sample per place and way of being there: the same spot on foot and
    // seated shows whether the game reads outside or inside the ship.
    final place = location.hierarchy.isEmpty ? '' : location.hierarchy.last.id;
    final how = _short(frame.actor.state.locomotion.name, 'ACTOR_LOCOMOTION_STATE_');
    final env = frame.actor.environment;
    _conditions.putIfAbsent(
      '$place|$how|${env.breathableAtmosphere}|${(env.externalTemperature / 5).round()}',
      () => {
        'place': place,
        'locomotion': how,
        'temperature_c': env.externalTemperature.round(),
        'radiation_rate': env.ambientRadiationRate,
        'breathable': env.breathableAtmosphere,
        'pressure_atm': frame.actor.vitals.pressure,
        'gravity_g': frame.actor.vitals.gravity,
      },
    );
  }

  Map<String, String> _describe(TelemetryStreamResponse frame) {
    final out = <String, String>{
      'game': _short(frame.game.state.name, 'GAME_STATE_') + (frame.game.menuOpen ? ' (pause menu)' : ''),
    };
    if (frame.hasActor()) _describeActor(frame.actor, out);
    if (frame.hasVehicle() && frame.vehicle.hasState()) _describeShip(frame.vehicle.state, out);
    if (frame.hasWeapons()) {
      final weapons = frame.weapons.weapons;
      out['weapons'] = '${weapons.where((w) => w.readyToFire).length} of ${weapons.length} ready';
      if (frame.weapons.countermeasures.isNotEmpty) {
        out['countermeasures'] = [
          for (final c in frame.weapons.countermeasures) '${_short(c.type.name, 'COUNTERMEASURE_TYPE_')} ${c.amount}',
        ].join(', ');
      }
    }
    return out;
  }

  void _describeActor(ActorFrame actor, Map<String, String> out) {
    final state = actor.state;
    out['pilot'] = [
      _short(state.locomotion.name, 'ACTOR_LOCOMOTION_STATE_'),
      if (state.crewRole != ActorCrewRole.ACTOR_CREW_ROLE_UNSPECIFIED) _short(state.crewRole.name, 'ACTOR_CREW_ROLE_'),
    ].join(', ');
    final location = state.location;
    if (location.hierarchy.isNotEmpty) {
      out['place'] =
          location.hierarchy.map((p) => p.displayName).join(' > ') + (location.armisticeZone ? ' (armistice)' : '');
    }
    if (actor.hasVitals()) {
      final v = actor.vitals;
      out['vitals'] = 'health ${_percent(v.health)}, oxygen ${_percent(v.oxygen)}';
    }
    if (actor.hasEnvironment()) {
      final env = actor.environment;
      out['conditions'] =
          '${env.externalTemperature.round()} °C outside the suit, '
          'radiation ${env.ambientRadiationRate.toStringAsFixed(2)}, '
          '${env.breathableAtmosphere ? 'breathable' : 'not breathable'}, '
          '${actor.vitals.pressure.toStringAsFixed(2)} atm, ${actor.vitals.gravity.toStringAsFixed(2)} g';
    }
  }

  void _describeShip(VehicleState ship, Map<String, String> out) {
    out['ship'] = '${ship.name} (${ship.className})';
    if (ship.hasHealth()) out['hull'] = '${(ship.health * 100).round()}%';
    if (ship.hasShields()) {
      out['shields'] =
          '${(ship.shields.level * 100).round()}%'
          '${ship.shields.faces.length > 1 ? ' (faces ${ship.shields.faces.map((f) => (f * 100).round()).join('/')})' : ''}';
    }
    if (ship.hasDoors()) {
      out['doors'] =
          '${_short(ship.doors.openState.name, 'DOOR_OPEN_STATE_')}, '
          '${_short(ship.doors.lockState.name, 'DOOR_LOCK_STATE_')}';
    }
    out['lights'] = ship.lightsEnabled ? 'on' : 'off';
    if (ship.hasFlight()) {
      final flight = ship.flight;
      out['landed'] = flight.state.isLanded ? 'yes' : 'no';
      if (flight.state.hasGear()) {
        out['gear'] = _short(flight.state.gear.name, 'VEHICLE_COMPONENT_DEPLOYMENT_STATE_');
      }
      if (flight.hasInstruments()) {
        final i = flight.instruments;
        out['fuel'] =
            'hydrogen ${(i.hydrogenFuel * 100).round()}%'
            '${i.hasQuantumFuel() ? ', quantum ${(i.quantumFuel * 100).round()}%' : ''}';
      }
    }
    if (ship.hasQuantumTravel()) {
      final q = ship.quantumTravel;
      out['quantum'] =
          _short(q.state.name, 'QUANTUM_TRAVEL_STATE_') +
          (q.hasDestination() ? ' to ${q.destination.displayName}' : '');
    }
    if (ship.hasAnnunciators()) {
      final warnings = [
        for (final entry in _annunciators(ship.annunciators).entries)
          if (entry.value.value > VehicleAnnunciator_AnnunciatorState.ANNUNCIATOR_STATE_OFF.value) entry.key,
      ];
      if (warnings.isNotEmpty) out['warnings'] = warnings.join(', ');
    }
  }

  static Map<String, VehicleAnnunciator_AnnunciatorState> _annunciators(VehicleAnnunciator a) => {
    'power': a.pwr,
    'weapons': a.wpn,
    'thrusters': a.thr,
    'shields': a.shld,
    'cooling': a.cool,
    'quantum drive': a.qdrv,
    'radar': a.radr,
    'proximity': a.prox,
    'incoming fire': a.hit,
    'missile': a.misl,
  };

  static String _percent(Gauge g) => g.max <= 0 ? '?' : '${(g.current / g.max * 100).round()}%';

  static String _short(String name, String prefix) =>
      (name.startsWith(prefix) ? name.substring(prefix.length) : name).toLowerCase().replaceAll('_', ' ');
}

/// Connects to the game, lists its actions, then prints changes until [stop]
/// completes or the stream ends. Throws [GrpcError] when the game refuses or
/// isn't there; nothing is retried.
Future<void> runProbe({
  required String passphrase,
  required ProbeSession session,
  required void Function(String line) log,
  required Future<void> stop,
  int port = kTelemetryPort,
}) async {
  // This PC only: there is deliberately no host option.
  final channel = ClientChannel(
    '127.0.0.1',
    port: port,
    options: const ChannelOptions(credentials: ChannelCredentials.insecure(), connectTimeout: Duration(seconds: 5)),
  );
  try {
    final client = GameTelemetryServiceClient(channel);
    final options = CallOptions(metadata: {'authorization': 'Bearer $passphrase'});
    final list = await client.listTriggerableActions(
      ListTriggerableActionsRequest(),
      options: options.mergedWith(CallOptions(timeout: const Duration(seconds: 5))),
    );
    session.actions(list.actions);
    log('connected: the game accepts ${list.actions.length} actions (none will be triggered)');

    final done = Completer<void>();
    final frames = client
        .telemetryStream(TelemetryStreamRequest(), options: options)
        .listen(
          (frame) => session.onFrame(frame).forEach(log),
          onError: (Object e, StackTrace s) {
            if (!done.isCompleted) done.completeError(e, s);
          },
          onDone: () {
            if (!done.isCompleted) done.complete();
          },
        );
    try {
      await Future.any([done.future, stop]);
    } finally {
      await frames.cancel();
    }
  } finally {
    await channel.terminate();
  }
}

/// What a refused or failed connection means, in words.
String explain(GrpcError error) => switch (error.code) {
  StatusCode.unauthenticated => 'The game refused the passphrase. Copy it again from the game\'s options.',
  StatusCode.resourceExhausted => 'Too many wrong passphrases. Wait a few seconds and try once more.',
  StatusCode.unavailable =>
    'No answer on 127.0.0.1:$kTelemetryPort. Is the game running, with Game '
        'Telemetry on in Options > Comms, FOIP, VR & Head Tracking, and a passphrase shown there?',
  _ => 'The game answered ${error.codeName}: ${error.message}',
};
