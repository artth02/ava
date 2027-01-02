import 'package:ava/game/domain/spoken_form.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('spokenForm', () {
    test('plain sentences are left as they are', () {
      const s = 'Gear down. Bringing us in nice and slow.';
      expect(spokenForm(s), s);
    });

    test('thousands separators go, the number stays', () {
      expect(spokenForm('There are 1,593 blueprints.'), 'There are 1593 blueprints.');
      expect(spokenForm('It costs 161,410,900 aUEC.'), 'It costs 161410900 A U E C.');
    });

    test('a comma between list items is kept', () {
      expect(spokenForm('Sizes 1, 2 and 3.'), 'Sizes 1, 2 and 3.');
    });

    test('approximate percentages in brackets become a spoken aside', () {
      expect(spokenForm('In Stanton: Hurston (~44%).'),
          'In Stanton: Hurston, about 44 percent.');
      expect(spokenForm('Iron (~44%) and Tin (~21%) are mined there.'),
          'Iron, about 44 percent, and Tin, about 21 percent, are mined there.');
    });

    test('speeds, distances and angles are said in full', () {
      expect(spokenForm('The Arrow is faster: 1,215 m/s, against 1,193 m/s.'),
          'The Arrow is faster: 1215 meters per second, against 1193 meters per second.');
      expect(spokenForm('Quantum at 283 Mm/s.'), 'Quantum at 283 megameters per second.');
      expect(spokenForm('Pitch 60 °/s, range 1 m.'),
          'Pitch 60 degrees per second, range 1 meter.');
      expect(spokenForm('Rated -40 to 80 °C.'), 'Rated -40 to 80 degrees Celsius.');
    });

    test('a range between numbers reads "to"', () {
      expect(spokenForm('Gimbal 2-3 degrees.'), 'Gimbal 2 to 3 degrees.');
      expect(spokenForm('Light core 1–2.'), 'Light core 1 to 2.');
    });

    test('a name with a hyphen keeps it', () {
      expect(spokenForm('The F7C-S Hornet Ghost.'), 'The F7C-S Hornet Ghost.');
      expect(spokenForm('Self-destruct armed.'), 'Self-destruct armed.');
    });

    test('the game\'s units and short forms are spelled as pilots say them', () {
      expect(spokenForm('Noted: 32 SCU of Quantainium, 64 SCU in total.'),
          'Noted: 32 S C U of Quantainium, 64 S C U in total.');
      expect(spokenForm('ETA 45 seconds to Crusader.'), 'E T A 45 seconds to Crusader.');
      expect(spokenForm('It deals 1,240 DPS (980 sustained DPS).'),
          'It deals 1240 D P S, 980 sustained D P S.');
      expect(spokenForm('Shields 5,000 HP, regen 120 HP/s.'),
          'Shields 5000 H P, regen 120 H P per second.');
      expect(spokenForm('Fires at 600 rpm.'), 'Fires at 600 R P M.');
    });

    test('time, mass and multipliers', () {
      expect(spokenForm('Crafting takes 2 min and 30 s.'),
          'Crafting takes 2 minutes and 30 seconds.');
      expect(spokenForm('Mass 1 kg, damage 1.15x.'), 'Mass 1 kilogram, damage 1.15 times.');
    });

    test('signatures in thousands', () {
      expect(spokenForm('IR 7.8k, EM 12k.'), 'I R 7.8 thousand, E M 12 thousand.');
    });

    test('part sizes', () {
      expect(spokenForm('Two S3 laser repeaters.'), 'Two size 3 laser repeaters.');
    });

    test('middle dots and dashes are pauses', () {
      expect(spokenForm('Gladius · light fighter — Aegis.'),
          'Gladius, light fighter, Aegis.');
    });

    test('nothing in, nothing out', () {
      expect(spokenForm(''), '');
      expect(spokenForm('   '), '');
    });
  });

  group('the markup of an article is not read out', () {
    // A line break stays a line break; only the words and stops are compared.
    String said(String t) => spokenForm(t).replaceAll(RegExp(r'\s+'), ' ');

    test('a heading line is its words and a stop, never the # mark', () {
      expect(said('# SIEGE OF TIBER\nThe Siege of Tiber was a key battle.'),
          'Siege of Tiber. The Siege of Tiber was a key battle.');
      expect(said('Losses were heavy.\n\n# BACKGROUND\n\nOn 18 February 2712 Orion was lost.'),
          'Losses were heavy. Background. On 18 February 2712 Orion was lost.');
      expect(said('## The Siege ##\nIt began.'), 'The Siege. It began.');
      expect(said('# Why?\nBecause.'), 'Why? Because.');
    });

    test('a hash that is no heading stays as it is', () {
      expect(spokenForm('Ship #1 in the race'), 'Ship #1 in the race');
      expect(spokenForm('#1 seed'), '#1 seed');
    });

    test('bold and italic keep the words only', () {
      expect(spokenForm('It was **the** end, and *then* some.'), 'It was the end, and then some.');
      expect(spokenForm('5 * 3 and 2 * 4'), '5 * 3 and 2 * 4');
    });
  });
}
