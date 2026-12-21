import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/game/domain/telemetry/spoken_warnings.dart';
import 'package:ava/game/domain/telemetry/warning_announcer.dart';
import 'package:flutter_test/flutter_test.dart';

LiveShip _ship({String className = 'A', int? hull = 100, int? shields = 100, int? hydrogen = 80, int? flares = 20, QuantumStatus? quantum}) => (
      name: className,
      className: className,
      poweredOff: false,
      landed: false,
      gear: null,
      doorsOpen: null,
      doorsLocked: null,
      lightsOn: false,
      hull: hull,
      shields: shields,
      shieldFaces: null,
      hydrogen: hydrogen,
      quantumFuel: null,
      weaponsReady: null,
      weapons: null,
      flares: flares,
      noise: null,
      quantum: quantum,
      destination: null,
      secondsToArrival: null,
    );

const LivePlace _vacuum = (
  name: null,
  system: null,
  jurisdiction: null,
  armistice: false,
  temperature: -80,
  radiation: 0,
  breathable: false,
  pressure: null,
  gravity: null,
);

void main() {
  var now = DateTime(2026);
  late WarningWatch watch;
  setUp(() {
    now = DateTime(2026);
    watch = WarningWatch(now: () => now);
  });
  void later(int seconds) => now = now.add(Duration(seconds: seconds));
  List<String> lines(LiveState state, {bool helmetOff = false}) =>
      [for (final w in watch.update(state, helmetOff: helmetOff, fullFlares: 20)) w.line];

  test('says a problem once, its worsening, and again only after it was gone a while', () {
    expect(lines(LiveState(ship: _ship(hull: 55))), ['Hull at 55 percent.']);
    expect(lines(LiveState(ship: _ship(hull: 40))), isEmpty);
    expect(lines(LiveState(ship: _ship(hull: 20))), ['Hull critical.']);
    expect(lines(LiveState(ship: _ship())), isEmpty);
    later(10);
    expect(lines(LiveState(ship: _ship(hull: 55))), isEmpty);
    expect(lines(LiveState(ship: _ship())), isEmpty);
    later(31);
    expect(lines(LiveState(ship: _ship(hull: 55))), ['Hull at 55 percent.']);
  });

  test('a ship switched on with shields still charging is not "shields down"', () {
    expect(lines(LiveState(ship: _ship(shields: 0))), isEmpty);
    expect(lines(LiveState(ship: _ship(shields: 90))), isEmpty);
    expect(lines(LiveState(ship: _ship(shields: 20))), ['Shields at 20 percent.']);
    expect(lines(LiveState(ship: _ship(shields: 0))), ['Shields down.']);
  });

  test('another ship starts over', () {
    expect(lines(LiveState(ship: _ship(hydrogen: 20))), ['Hydrogen at 20 percent.']);
    expect(lines(LiveState(ship: _ship(className: 'B', hydrogen: 20))), ['Hydrogen at 20 percent.']);
  });

  test('no air is said only with the helmet off and outside a cabin', () {
    expect(lines(const LiveState(place: _vacuum)), isEmpty);
    expect(lines(LiveState(ship: _ship(), place: _vacuum), helmetOff: true), isEmpty);
    expect(lines(const LiveState(place: _vacuum), helmetOff: true), ['No air. Helmet.']);
  });

  test('a minor lamp is quiet, a major one is a fault', () {
    final ship = _ship();
    expect(lines(LiveState(ship: ship, warnings: const {LiveWarning.cooling})), isEmpty);
    expect(
      lines(LiveState(
          ship: ship, warnings: const {LiveWarning.cooling}, majorFaults: const {LiveWarning.cooling})),
      ['Cooling fault.'],
    );
  });

  test('urgent lines go at once, the rest waits for quiet and is dropped if it passed', () async {
    var talking = true;
    final said = <String>[];
    final announcer = WarningAnnouncer(
        watch: watch, say: said.add, busy: () => talking, retry: const Duration(milliseconds: 1));
    void frame(LiveState state) => announcer.announce(watch.update(state, fullFlares: 20));

    frame(LiveState(ship: _ship(hydrogen: 20, flares: 2), warnings: const {LiveWarning.missile}));
    expect(said, ['Missile.']);

    // The flares were replaced before she got to say they were low.
    frame(LiveState(ship: _ship(hydrogen: 20)));
    talking = false;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(said, ['Missile.', 'Hydrogen at 20 percent.']);
    announcer.reset();
  });
  test('the thruster lamp is not a fault while the drive aligns, travels or cools down', () {
    LiveState jump(QuantumStatus q) => LiveState(
          ship: _ship(quantum: q),
          majorFaults: const {LiveWarning.thrusters},
        );
    for (final q in [QuantumStatus.aligning, QuantumStatus.travelling, QuantumStatus.cooldown]) {
      expect(lines(jump(q)), isEmpty, reason: '$q');
    }
    // Still lit once the drive is idle: a real fault, said once.
    expect(lines(jump(QuantumStatus.idle)), ['Thruster fault.']);
    expect(lines(jump(QuantumStatus.idle)), isEmpty);
  });
}
