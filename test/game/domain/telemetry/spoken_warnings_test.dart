import 'package:ava/game/domain/loadout/gear_stats.dart';
import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/game/domain/telemetry/spoken_warnings.dart';
import 'package:ava/game/domain/telemetry/warning_announcer.dart';
import 'package:flutter_test/flutter_test.dart';

LiveShip _ship({bool off = false, String className = 'A', int? hull = 100, int? shields = 100, int? hydrogen = 80, int? flares = 20, QuantumStatus? quantum, String? destination, int? eta}) => (
      name: className,
      className: className,
      poweredOff: off,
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
      destination: destination,
      secondsToArrival: eta,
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

  test('shields dropped for a quantum trip are not "shields down"', () {
    LiveState at(int shields, QuantumStatus quantum) => LiveState(ship: _ship(shields: shields, quantum: quantum));

    expect(lines(at(100, QuantumStatus.idle)), isEmpty);
    expect(lines(at(0, QuantumStatus.travelling)), isEmpty);
    expect(lines(at(0, QuantumStatus.cooldown)), isEmpty);
    expect(lines(at(10, QuantumStatus.idle)), isEmpty, reason: 'still charging');
    expect(lines(at(90, QuantumStatus.idle)), isEmpty);
    expect(lines(at(0, QuantumStatus.idle)), ['Shields down.']);
  });

  test('shields charging after the ship is powered back on are not "shields down"', () {
    expect(lines(LiveState(ship: _ship(shields: 100))), isEmpty);
    expect(lines(LiveState(ship: _ship(off: true, shields: null))), isEmpty);
    expect(lines(LiveState(ship: _ship(shields: 0))), isEmpty);
    expect(lines(LiveState(ship: _ship(shields: 90))), isEmpty);
    expect(lines(LiveState(ship: _ship(shields: 0))), ['Shields down.']);
  });

  test('the vacuum reading is not a cold to rate the armor against', () {
    const space = (
      name: null,
      system: null,
      jurisdiction: null,
      armistice: false,
      temperature: -273,
      radiation: 0.0,
      breathable: false,
      pressure: null,
      gravity: null,
    );
    const rated = GearRange(min: -60, max: 80);
    expect(watch.update(const LiveState(place: space), rated: rated), isEmpty);
    expect([for (final w in watch.update(const LiveState(place: _vacuum), rated: rated)) w.key],
        [WarningKey.tooCold]);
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

  group('how a warning should sound', () {
    List<SpokenWarning> due(LiveState state) => watch.update(state, fullFlares: 20);

    LiveShip parkedWith({int? hull = 100, int? hydrogen = 80}) => (
          name: 'A', className: 'A', poweredOff: false, landed: true, gear: null, doorsOpen: null,
          doorsLocked: null, lightsOn: false, hull: hull, shields: 100, shieldFaces: null, hydrogen: hydrogen,
          quantumFuel: null, weaponsReady: null, weapons: null, flares: 20, noise: null, quantum: null,
          destination: null, secondsToArrival: null,
        );

    LiveShip parked({int? hull = 100}) => parkedWith(hull: hull);

    test('calm when parked, concerned when flying, sharp when urgent', () {
      expect(due(LiveState(ship: parked(hull: 55))).single.tone, WarningTone.calm);
      watch.reset();
      expect(due(LiveState(ship: _ship(hull: 55))).single.tone, WarningTone.concerned);
      watch.reset();
      final critical = due(LiveState(ship: _ship(hull: 20))).single;
      expect(critical.tone, WarningTone.sharp);
      expect(critical.level, 2);
    });

    test('everything is sharp for a while after a missile or fire', () {
      expect(due(LiveState(ship: parked(), warnings: const {LiveWarning.incomingFire})).single.tone, WarningTone.sharp);
      later(10);
      final hydrogen = due(LiveState(ship: parkedWith(hydrogen: 20)));
      expect(hydrogen.single.tone, WarningTone.sharp);
      later(30);
      watch.reset();
      expect(due(LiveState(ship: parkedWith(hydrogen: 20))).single.tone, WarningTone.calm);
    });

    test('carries what a line may mention, the same facts as the standard line', () {
      final hull = due(LiveState(ship: _ship(hull: 55))).single;
      expect(hull.args, {'n': '55'});
      expect(hull.line, 'Hull at 55 percent.');
      final fault = due(LiveState(ship: _ship(), warnings: const {LiveWarning.cooling}, majorFaults: const {LiveWarning.cooling}))
          .single;
      expect(fault.args, {'system': 'cooling'});
    });

    test('the standard line is untouched by any of it', () {
      expect(lines(LiveState(ship: parked(hull: 55))), ['Hull at 55 percent.']);
    });

    test('the announcer says a persona\'s wording when it has one, else the standard line', () async {
      final said = <String>[];
      final announcer = WarningAnnouncer(
          watch: watch,
          say: said.add,
          busy: () => false,
          retry: const Duration(milliseconds: 1),
          themed: (w) => w.key == WarningKey.hull ? 'Hull, ${w.args['n']}, ${w.tone.name}.' : null);
      announcer.announce(watch.update(LiveState(ship: _ship(hull: 55, hydrogen: 20)), fullFlares: 20));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(said, ['Hull, 55, concerned.', 'Hydrogen at 20 percent.']);
      announcer.reset();
    });
  });

  group('a quantum trip', () {
    LiveState travelling(int eta, {String? to = 'Crusader'}) =>
        LiveState(ship: _ship(quantum: QuantumStatus.travelling, destination: to, eta: eta));
    List<String> said(LiveState s) => [for (final w in watch.update(s)) w.line];

    test('under 30 seconds says nothing', () {
      expect(said(travelling(25)), isEmpty);
      expect(said(travelling(5)), isEmpty);
    });

    test('30 to 60 seconds says its length once, and no arrival call', () {
      expect(said(travelling(45)), ['ETA 45 seconds to Crusader.']);
      expect(said(travelling(40)), isEmpty);
      expect(said(travelling(8)), isEmpty);
    });

    test('over a minute says its length, then how long is left when nearly there', () {
      expect(said(travelling(150)), ['ETA 3 minutes to Crusader.']);
      expect(said(travelling(60)), isEmpty);
      expect(said(travelling(11)), isEmpty);
      expect(said(travelling(10)), ['Arriving in 10 seconds.']);
      expect(said(travelling(6)), isEmpty);
    });

    test('the call cuts in, the length does not, and both are calm', () {
      final start = watch.update(travelling(150)).single;
      expect((start.urgent, start.tone), (false, WarningTone.calm));
      final end = watch.update(travelling(9)).single;
      expect((end.urgent, end.tone, end.args['time']), (true, WarningTone.calm, '9 seconds'));
    });

    test('without a destination it still says the time', () {
      expect(said(travelling(90, to: null)), ['ETA 2 minutes.']);
    });

    test('the next jump is a new trip', () {
      said(travelling(90));
      said(travelling(9));
      said(LiveState(ship: _ship(quantum: QuantumStatus.cooldown)));
      later(2);
      expect(said(travelling(120)), ['ETA 2 minutes to Crusader.']);
    });

    test('a trip seen only near its end is judged on what it first shows', () {
      expect(said(travelling(8)), isEmpty);
    });
  });
}
