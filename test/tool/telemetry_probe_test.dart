import 'dart:convert';

import 'package:ava/game/data/telemetry/proto/sc/game/telemetry/v1/api.pb.dart';
import 'package:ava/game/data/telemetry/proto/sc/game/telemetry/v1/types.pb.dart';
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
}
