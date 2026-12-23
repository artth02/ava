import 'dart:convert';

import 'package:ava/game/data/telemetry/proto/sc/game/telemetry/v1/api.pb.dart';
import 'package:ava/game/data/telemetry/proto/sc/game/telemetry/v1/types.pb.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/telemetry/probe_core.dart';

TelemetryStreamResponse _frame({double temperature = 22, double hull = 1}) => TelemetryStreamResponse(
  game: GameFrame(state: GameState.GAME_STATE_IN_GAME),
  vehicle: VehicleFrame(
    state: VehicleState(name: 'Aegis Gladius', className: 'AEGS_Gladius', health: hull),
  ),
  actor: ActorFrame(
    state: ActorState(
      locomotion: ActorLocomotionState.ACTOR_LOCOMOTION_STATE_SEATED,
      playerName: 'SecretHandle',
      location: ActorLocation(
        hierarchy: [
          LocationName(id: 'stanton', displayName: 'Stanton'),
          LocationName(id: 'lorville', displayName: 'Lorville'),
        ],
      ),
    ),
    vitals: ActorVitals(pressure: 1, gravity: 1),
    environment: ActorEnvironment(externalTemperature: temperature, breathableAtmosphere: true),
  ),
);

void main() {
  test('prints what changed and saves ids, never the player', () {
    final session = ProbeSession()..actions([TriggerableAction(actionName: 'v_lights', category: 'vehicle')]);
    final lines = [_frame(), _frame(), _frame(hull: 0.5)].expand(session.onFrame).toList();

    expect(lines, contains('ship: Aegis Gladius (AEGS_Gladius)'));
    expect(lines, contains('place: Stanton > Lorville'));
    expect(lines.where((l) => l.startsWith('ship:')), hasLength(1));
    expect(lines.where((l) => l.startsWith('hull:')), ['hull: 100%', 'hull: 50%']);

    final report = session.report();
    expect(report['ships'], {'AEGS_Gladius': 'Aegis Gladius'});
    expect(report['places'], {'stanton': 'Stanton', 'lorville': 'Lorville'});
    expect(report['conditions'], hasLength(1));
    expect((report['frames']! as Map)['count'], 3);
    expect(jsonEncode(report) + lines.join(), isNot(contains('SecretHandle')));
  });

  test('a value that goes away is shown as gone', () {
    final session = ProbeSession()..onFrame(_frame());
    final lines = session.onFrame(TelemetryStreamResponse(game: GameFrame(state: GameState.GAME_STATE_LOADING)));
    expect(lines, containsAll(['game: loading', 'ship: -', 'place: -']));
  });
  group('the last few of everything the game sends', () {
    TelemetryStreamResponse withEvent(int n, GameEvent_GameEventType type) => _frame(hull: 1 - n / 100)
      ..events = EventsFrame(events: [GameEvent(type: type)])
      ..header = FrameHeader(sequence: Int64(n), gameTimeUnixMs: Int64(1000 + n));

    test('keeps 5 per event type and 5 changes per part, newest last', () {
      final recent = RecentEmissions();
      for (var n = 1; n <= 8; n++) {
        recent.add(withEvent(n, GameEvent_GameEventType.GAME_EVENT_TYPE_ACTOR_DOWNED));
      }
      recent.add(withEvent(9, GameEvent_GameEventType.GAME_EVENT_TYPE_ACTOR_DEAD));
      final types = recent.report()['types']! as Map;

      final downed = types['event:GAME_EVENT_TYPE_ACTOR_DOWNED']! as List;
      expect(downed, hasLength(5));
      expect((downed.first as Map)['sequence'], '4');
      expect((downed.last as Map)['sequence'], '8');
      expect((downed.last as Map)['around'], containsPair('ship', 'AEGS_Gladius'));
      expect(types['event:GAME_EVENT_TYPE_ACTOR_DEAD'], hasLength(1));
      expect(types['vehicle'], hasLength(5));
      expect(types['actor'], hasLength(1), reason: 'unchanged content is not kept again');
      expect(types.keys, containsAll(['game', 'actor', 'vehicle']));
    });

    test('never keeps the handle, the credits, the contract or the network statistics', () {
      final recent = RecentEmissions();
      final frame = _frame();
      frame.actor.state
        ..uecBalance = Int64(123456789)
        ..trackedContract = ActorContract(revision: 1, details: ContractDetails(title: 'SecretContract'));
      frame.game.debug = GameDebugInfo(fps: 144);
      recent.add(frame);

      final text = jsonEncode(recent.report());
      expect(text, isNot(contains('SecretHandle')));
      expect(text, isNot(contains('123456789')));
      expect(text, isNot(contains('SecretContract')));
      expect(text, isNot(contains('fps')));
      expect(text, contains('Lorville'));
    });
  });
  test('every change is one line holding only what changed, without the player', () {
    final lines = <String>[];
    final session = ProbeSession()..record = lines.add;
    session
      ..onFrame(_frame())
      ..onFrame(_frame())
      ..onFrame(_frame(hull: 0.5))
      ..onFrame(_frame(hull: 0.5)..events = EventsFrame(events: [GameEvent(type: GameEvent_GameEventType.GAME_EVENT_TYPE_ACTOR_DOWNED)]))
      ..onFrame(TelemetryStreamResponse(game: GameFrame(state: GameState.GAME_STATE_IN_GAME)));

    expect(lines, hasLength(4), reason: 'an unchanged frame writes nothing');
    final decoded = [for (final l in lines) jsonDecode(l) as Map];
    expect(decoded[0]['changed'], containsPair('actor.state.location.hierarchy.1.id', 'lorville'));
    expect(decoded[1]['changed'], {'vehicle.state.health': 0.5});
    expect(decoded[2]['events'], ['GAME_EVENT_TYPE_ACTOR_DOWNED']);
    expect(decoded[3]['changed'], containsPair('vehicle.state.health', null));
    expect(lines.join(), isNot(contains('SecretHandle')));
  });
}
