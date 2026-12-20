import 'package:ava/game/domain/loadout/gear_stats.dart';
import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/game/domain/telemetry/live_focus.dart';
import 'package:flutter_test/flutter_test.dart';

LiveShip _ship({bool? landed = false, QuantumStatus? quantum, int? hydrogen = 100, int? quantumFuel = 100}) => (
      name: 'Gladius',
      className: 'AEGS_Gladius',
      poweredOff: false,
      landed: landed,
      gear: null,
      doorsOpen: null,
      doorsLocked: null,
      lightsOn: false,
      hull: 100,
      shields: 100,
      shieldFaces: null,
      hydrogen: hydrogen,
      quantumFuel: quantumFuel,
      weaponsReady: null,
      weapons: null,
      flares: null,
      noise: null,
      quantum: quantum,
      destination: null,
      secondsToArrival: null,
    );

LivePilot _pilot({Posture posture = Posture.seated, int health = 100, int oxygen = 100}) =>
    (posture: posture, role: null, health: health, oxygen: oxygen, hunger: 100, thirst: 100);

LivePlace _place({bool breathable = true, int temperature = 21}) => (
      name: 'Nyx I',
      system: 'Nyx',
      jurisdiction: null,
      armistice: false,
      temperature: temperature,
      radiation: 0,
      breathable: breathable,
      pressure: 1,
      gravity: 1,
    );

void main() {
  const rated = GearRange(min: -31, max: 61);

  test('the ship decides the scene while the pilot is in it', () {
    LiveScene scene(LiveShip ship) => liveFocus(LiveState(ship: ship, pilot: _pilot()), {}).scene;

    expect(scene(_ship(quantum: QuantumStatus.travelling)), LiveScene.quantum);
    expect(scene(_ship(quantum: QuantumStatus.cooldown)), LiveScene.flying);
    expect(scene(_ship(landed: true)), LiveScene.landed);
    expect(scene(_ship(landed: null)), LiveScene.inShip);
  });

  test('out of a ship, the air decides between on foot and outside', () {
    LiveScene scene(LivePlace place) =>
        liveFocus(LiveState(pilot: _pilot(posture: Posture.onFoot), place: place), {}).scene;

    expect(scene(_place()), LiveScene.onFoot);
    expect(scene(_place(breathable: false)), LiveScene.outside);
    expect(
      liveFocus(LiveState(ship: _ship(), pilot: _pilot(posture: Posture.eva)), {}).scene,
      LiveScene.outside,
    );
  });

  test('a missile or incoming fire is combat; another lamp is not', () {
    final state = LiveState(ship: _ship(), pilot: _pilot());

    expect(liveFocus(state, {LiveWarning.missile}).combat, isTrue);
    expect(liveFocus(state, {LiveWarning.incomingFire}).combat, isTrue);
    expect(liveFocus(state, {LiveWarning.weapons}).combat, isFalse);
  });

  test('air and temperature count only when they reach the pilot', () {
    final cold = _place(breathable: false, temperature: -48);

    expect(
      liveFocus(LiveState(pilot: _pilot(posture: Posture.onFoot), place: cold), {}, rated: rated).alerts,
      [LiveAlert.noAir, LiveAlert.tooCold],
    );
    expect(liveFocus(LiveState(ship: _ship(), pilot: _pilot(), place: cold), {}, rated: rated).alerts, isEmpty);
    expect(
      liveFocus(LiveState(pilot: _pilot(), place: _place(temperature: 80)), {}, rated: rated).alerts,
      [LiveAlert.tooHot],
    );
  });

  test('critical vitals are called out anywhere', () {
    final state = LiveState(ship: _ship(), pilot: _pilot(oxygen: 24, health: 29));

    expect(liveFocus(state, {}).alerts, [LiveAlert.oxygenLow, LiveAlert.healthLow]);
  });

  test('low fuel asks for a refuel only once landed', () {
    List<LiveAlert> alerts(LiveShip ship) => liveFocus(LiveState(ship: ship, pilot: _pilot()), {}).alerts;

    expect(alerts(_ship(landed: true, hydrogen: 24)), [LiveAlert.refuel]);
    expect(alerts(_ship(landed: true, quantumFuel: 12)), [LiveAlert.refuel]);
    expect(alerts(_ship(hydrogen: 5)), isEmpty);
    expect(alerts(_ship(landed: true, hydrogen: 25)), isEmpty);
  });

  test('limits are strict: at the limit is still fine', () {
    expect(hullLevel(60), LiveLevel.normal);
    expect(hullLevel(59), LiveLevel.warn);
    expect(hullLevel(29), LiveLevel.danger);
    expect(shieldLevel(24), LiveLevel.danger);
    expect(needLevel(22), LiveLevel.warn);
    expect(fuelLevel(null), LiveLevel.normal);
  });
}
