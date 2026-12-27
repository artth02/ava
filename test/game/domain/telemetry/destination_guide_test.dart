import 'package:ava/game/domain/telemetry/destination_guide.dart';
import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/game/domain/telemetry/spoken_warnings.dart';
import 'package:flutter_test/flutter_test.dart';

LiveShip _ship({String? destination, QuantumStatus? quantum, int? hull = 100}) => (
      name: 'A',
      className: 'A',
      poweredOff: false,
      landed: false,
      gear: null,
      doorsOpen: null,
      doorsLocked: null,
      lightsOn: false,
      hull: hull,
      shields: null,
      shieldFaces: null,
      hydrogen: null,
      quantumFuel: null,
      weaponsReady: null,
      weapons: null,
      flares: null,
      noise: null,
      quantum: quantum,
      destination: destination,
      secondsToArrival: null,
    );

LivePlace _in(String system) => (
      name: null,
      system: system,
      jurisdiction: null,
      armistice: false,
      temperature: null,
      radiation: null,
      breathable: null,
      pressure: null,
      gravity: null,
    );

const _file = '''
{"systems": [
  {"name": "Stanton", "space": "UEE space", "policed": true},
  {"name": "Pyro", "space": "unclaimed space", "policed": false},
  {"name": "Nyx", "space": "unclaimed space", "policed": false}],
 "places": [
  {"name": "Levski", "system": "Nyx", "law": "local"},
  {"name": "Nyx", "system": "Nyx"},
  {"name": "Ruin Station", "system": "Pyro", "holder": "Rough & Ready"},
  {"name": "Checkmate", "system": "Pyro", "law": "local"},
  {"name": "Monox", "aliases": ["Pyro II"], "system": "Pyro", "air": "bad"},
  {"name": "Pyro I", "system": "Pyro", "climate": "hot", "danger": "violent storms"},
  {"name": "Lorville", "system": "Stanton"},
  {"name": "Calliope", "system": "Stanton", "climate": "cold"}]}
''';

void main() {
  final guide = DestinationGuide.fromJson(_file);

  test('a gang-held place is named with its holder, and no law line follows', () {
    expect(guide.lines('Ruin Station', fromSystem: 'Pyro'), ['Ruin Station is Rough & Ready territory.']);
  });

  test('no law, bad air and the way into another system, most important first', () {
    expect(guide.lines('Monox', fromSystem: 'Stanton'), [
      'That takes you to Monox, in Pyro, unclaimed space.',
      'No law at Monox.',
      'Monox has bad air. Helmet on.',
    ]);
  });

  test('another system names the place, not only the system', () {
    // A local authority keeps law out of it: the way in is all that is said.
    expect(guide.lines('Levski', fromSystem: 'Stanton'), ['That takes you to Levski, in Nyx, unclaimed space.']);
    // Said as the pilot spoke it, the place is still named as the file has it.
    expect(guide.lines('pyro ii', fromSystem: 'Stanton').first, 'That takes you to Monox, in Pyro, unclaimed space.');
    // A place that is the system itself has no "in".
    expect(guide.lines('Nyx', fromSystem: 'Stanton').first, 'That takes you into Nyx, unclaimed space.');
  });

  test('the game\'s "Nyx System" is the pilot already being in Nyx: no way-in line', () {
    // The place's system arrives as "<name> System" (`NyxSolarSystem` is "Nyx System").
    expect(guide.lines('Monox', fromSystem: 'Pyro System'), ['No law at Monox.', 'Monox has bad air. Helmet on.']);
    expect(guide.lines('Levski', fromSystem: 'Nyx System'), isEmpty);
    expect(guide.lines('Monox', fromSystem: 'Stanton System').first, 'That takes you to Monox, in Pyro, unclaimed space.');
  });

  test('a damaged hull is said with the missing law', () {
    expect(guide.lines('Monox', fromSystem: 'Pyro', hull: 50).first, 'Hull at 50, and no law there.');
  });

  test('a local authority says nothing about law', () {
    expect(guide.lines('Checkmate', fromSystem: 'Pyro'), isEmpty);
  });

  test('a policed place speaks of the law only to a pilot who is wanted', () {
    expect(guide.lines('Lorville', fromSystem: 'Stanton'), isEmpty);
    expect(guide.lines('Lorville', fromSystem: 'Stanton', crimeStat: 2), ["You're wanted, and Lorville is policed."]);
  });

  test('heat, cold and storms; an alias and spelling do not matter', () {
    expect(guide.lines('pyro i', fromSystem: 'Pyro').skip(1), ['Pyro I has violent storms.', 'Pyro I is hot. Check your armor.']);
    expect(guide.lines('Calliope', fromSystem: 'Stanton'), ['Calliope is cold. Check your armor.']);
    expect(guide.lines('Pyro II', fromSystem: 'Pyro'), contains('Monox has bad air. Helmet on.'));
  });

  test('a place the file lacks gets nothing, and a bad file fails loudly', () {
    expect(guide.lines('Somewhere', fromSystem: 'Pyro'), isEmpty);
    expect(() => DestinationGuide.fromJson('{"systems": [], "places": [{"name": "X", "system": "Pyro"}]}'),
        throwsFormatException);
    expect(() => DestinationGuide.fromJson('[]'), throwsFormatException);
  });

  group('said by the watch', () {
    late WarningWatch watch;
    setUp(() => watch = WarningWatch());
    List<String> said(LiveState s) => [for (final w in watch.update(s, destinations: guide)) w.line];

    LiveState lining(String destination, {QuantumStatus q = QuantumStatus.aligning}) =>
        LiveState(ship: _ship(destination: destination, quantum: q), place: _in('Pyro'));

    test('once while lining up, not before, and again for another destination', () {
      expect(said(lining('Ruin Station', q: QuantumStatus.idle)), isEmpty);
      expect(said(lining('Ruin Station')), ['Ruin Station is Rough & Ready territory.']);
      expect(said(lining('Ruin Station', q: QuantumStatus.travelling)), isEmpty);
      expect(said(lining('Monox')), ['No law at Monox. Monox has bad air. Helmet on.']);
    });

    test('a destination nobody knows raises nothing', () {
      expect(said(lining('Somewhere')), isEmpty);
      expect(watch.holds(WarningKey.destination), isFalse);
    });
  });
}
