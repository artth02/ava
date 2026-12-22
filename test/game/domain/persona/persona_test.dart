import 'dart:io';
import 'dart:math';

import 'package:ava/game/domain/persona/persona.dart';
import 'package:ava/game/domain/persona/persona_catalog.dart';
import 'package:ava/game/domain/persona/persona_pack.dart';
import 'package:ava/game/domain/telemetry/spoken_warnings.dart';
import 'package:flutter_test/flutter_test.dart';

late PersonaPack pack;

SpokenWarning _warning(WarningKey key, WarningTone tone, {int level = 1, Map<String, String> args = const {'n': '20'}}) =>
    (key: key, line: 'standard', urgent: tone == WarningTone.sharp, level: level, tone: tone, args: args);

void main() {
  setUpAll(() => pack = PersonaPack.fromJson(File(kPersonaCatalog.first.asset).readAsStringSync()));

  group('the address', () {
    test('is used about one reply in four and never twice in a row', () {
      final persona = Persona(pack, random: Random(11));
      var addressed = 0;
      var last = false;
      const runs = 2000;
      for (var i = 0; i < runs; i++) {
        final line = persona.smallTalk('thanks')!;
        final has = line.toLowerCase().contains('boss');
        if (has) addressed++;
        expect(has && last, isFalse, reason: 'twice in a row at $i');
        last = has;
      }
      expect(addressed / runs, inInclusiveRange(0.12, 0.28));
    });

    test('is never used when the pilot turned it off', () {
      final persona = Persona(pack, address: '', random: Random(2));
      for (var i = 0; i < 400; i++) {
        expect(persona.smallTalk('greeting')!.toLowerCase(), isNot(contains('boss')));
        expect(persona.command('flight_ready')!.toLowerCase(), isNot(contains('boss')));
      }
    });

    test('is the pilot\'s own word when they set one', () {
      final persona = Persona(pack, address: 'Captain', random: Random(5));
      final said = {for (var i = 0; i < 300; i++) persona.smallTalk('thanks')!};
      expect(said.any((l) => l.contains('Captain')), isTrue);
      expect(said.any((l) => l.toLowerCase().contains('boss')), isFalse);
    });

    test('a plain line carries the character without it', () {
      final persona = Persona(pack, address: '', random: Random(8));
      final said = {for (var i = 0; i < 100; i++) persona.command('toggle_lights', readBackKey: 'off')!};
      expect(said.length, greaterThanOrEqualTo(2));
    });
  });

  group('a line', () {
    test('is never the one said last for that slot', () {
      final persona = Persona(pack, address: '', random: Random(3));
      String? last;
      for (var i = 0; i < 200; i++) {
        final line = persona.command('afterburner')!;
        expect(line, isNot(last));
        last = line;
      }
    });

    test('is null for a command the pack does not word, so the standard line is said', () {
      expect(Persona(pack).command('no_such_action'), isNull);
    });

    test('a read-back that is not worded falls back to the command\'s general lines', () {
      final line = Persona(pack, address: '').command('toggle_landing_gear', readBackKey: 'sideways');
      expect(line, isNotNull);
    });

    test('starts with a capital even when it starts with a filled placeholder', () {
      final persona = Persona(pack, address: '', random: Random(4));
      final line = persona.warning(_warning(WarningKey.hydrogen, WarningTone.sharp, args: const {'n': '9', 'fuel': 'hydrogen'}));
      expect(line, startsWith('Hydrogen'));
    });

    test('is not said when a placeholder is left (null: the standard line stands)', () {
      expect(Persona(pack, address: '').warning(_warning(WarningKey.hull, WarningTone.calm, args: const {})), isNull);
    });
  });

  group('warnings by context', () {
    test('a sharp one is short, plain and has no joke or address', () {
      final persona = Persona(pack, random: Random(1));
      for (var i = 0; i < 100; i++) {
        final line = persona.warning(_warning(WarningKey.shields, WarningTone.sharp))!;
        expect(line, 'Shields at 20!');
      }
      expect(persona.warning(_warning(WarningKey.missile, WarningTone.sharp, args: const {})), anyOf('Missile! Break!', 'Missile, incoming!'));
    });

    test('the same problem is worded differently by tone', () {
      final persona = Persona(pack, address: '', random: Random(6));
      final calm = {for (var i = 0; i < 80; i++) persona.warning(_warning(WarningKey.hull, WarningTone.calm, args: const {'n': '40'}))!};
      final concerned = {for (var i = 0; i < 80; i++) persona.warning(_warning(WarningKey.hull, WarningTone.concerned, args: const {'n': '40'}))!};
      expect(calm.intersection(concerned), isEmpty);
      expect(calm.every((l) => l.contains('40')), isTrue);
      expect(concerned.every((l) => l.contains('40')), isTrue);
    });

    test('level 2 uses its own lines', () {
      final persona = Persona(pack, address: '');
      expect(persona.warning(_warning(WarningKey.hull, WarningTone.sharp, level: 2, args: const {'n': '9'})), 'Hull critical! Get out!');
    });

    test('the destination guide is left as the guide wrote it', () {
      expect(Persona(pack).warning(_warning(WarningKey.destination, WarningTone.calm)), isNull);
    });
  });

  group('Noted', () {
    test('changes the lead and keeps what was noted word for word', () {
      final persona = Persona(pack, address: '', random: Random(9));
      for (var i = 0; i < 20; i++) {
        final said = persona.noted("Noted: another Gladius, that's 2.")!;
        expect(said, endsWith("Another Gladius, that's 2."));
        expect(said, isNot(contains('Noted')));
      }
    });

    test('is null for anything that is not a note', () {
      expect(Persona(pack).noted('Undone.'), isNull);
      expect(Persona(pack).noted('Noted: '), isNull);
    });
  });

  group('lore frame', () {
    const answer = 'Quantainium sells best at Lorville (~88,000 aUEC).';

    test('never changes the answer: it is whole inside what is said, or only its last full stop differs', () {
      final persona = Persona(pack, address: '', random: Random(1));
      var framed = 0;
      for (var i = 0; i < 400; i++) {
        final said = persona.frameLore(answer);
        if (said == null) continue;
        framed++;
        final body = answer.substring(0, answer.length - 1);
        expect(said, contains(body), reason: said);
      }
      expect(framed, greaterThan(40));
    });

    test('is on about one answer in three, never two in a row', () {
      final persona = Persona(pack, random: Random(21));
      var framed = 0;
      var last = false;
      const runs = 3000;
      for (var i = 0; i < runs; i++) {
        final has = persona.frameLore(answer) != null;
        if (has) framed++;
        expect(has && last, isFalse);
        last = has;
      }
      expect(framed / runs, inInclusiveRange(0.2, 0.36));
    });

    test('leaves a long answer, a question, a list and several sentences alone', () {
      final persona = Persona(pack, random: Random(1));
      for (var i = 0; i < 100; i++) {
        expect(persona.frameLore('${'Word ' * 40}.'), isNull);
        expect(persona.frameLore('Want a type or a mission giver?'), isNull);
        expect(persona.frameLore('Best fighters by DPS: A, B and C.\nMore.'), isNull);
        expect(persona.frameLore('One thing. Another thing.'), isNull);
        expect(persona.frameLore('No full stop'), isNull);
      }
    });
  });
}
