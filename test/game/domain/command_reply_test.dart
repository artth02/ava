import 'dart:io';
import 'dart:math';

import 'package:ava/game/domain/command_reply.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:ava/game/domain/persona/persona.dart';
import 'package:ava/game/domain/persona/persona_catalog.dart';
import 'package:ava/game/domain/persona/persona_pack.dart';
import 'package:flutter_test/flutter_test.dart';

IntentSpec _spec(String action) => kIntentByAction[action]!;

void main() {
  group('the catalogue', () {
    test('every command has a line to say, each a short sentence, no repeats', () {
      for (final spec in kIntentCatalog) {
        final all = [spec.replies, for (final (_, lines) in spec.readBacks) lines];
        for (final lines in all) {
          expect(lines, isNotEmpty, reason: spec.action);
          expect(lines.toSet(), hasLength(lines.length), reason: '${spec.action}: $lines');
          for (final line in lines) {
            expect(line.trim(), line, reason: spec.action);
            expect(line, endsWith('.'), reason: '${spec.action}: "$line"');
            expect(line.split(' ').length, lessThanOrEqualTo(6),
                reason: '${spec.action}: "$line" is long for mid-flight');
          }
        }
        for (final (phrases, _) in spec.readBacks) {
          expect(phrases, isNotEmpty, reason: spec.action);
        }
      }
    });

    test("a toggle's plain lines never say a read-back (a state A.V.A can't see)", () {
      for (final spec in kIntentCatalog) {
        final readBack = {for (final (_, lines) in spec.readBacks) ...lines};
        expect(spec.replies.where(readBack.contains), isEmpty, reason: spec.action);
      }
    });
  });

  group('replyLinesFor', () {
    test('reads back what was asked', () {
      expect(replyLinesFor(_spec('toggle_lights'), 'turn off the lights'),
          ['Lights off.', 'Going dark.']);
      expect(replyLinesFor(_spec('toggle_lights'), 'lights on'), ['Lights on.']);
      expect(replyLinesFor(_spec('toggle_shields'), 'drop the shields'),
          ['Shields down.', 'Dropping shields.']);
    });

    test('nothing to read back: the plain lines', () {
      expect(replyLinesFor(_spec('toggle_lights'), 'toggle lights'),
          _spec('toggle_lights').replies);
    });

    test('matches whole words: "unlock" is not "lock"', () {
      expect(replyLinesFor(_spec('lock_doors'), 'unlock the doors'),
          ['Unlocking the doors.', 'Doors unlocked.']);
      expect(replyLinesFor(_spec('lock_doors'), 'lock the doors'),
          ['Locking the doors.', 'Doors locked.']);
    });

    test('a hyphen or capitals still match', () {
      expect(replyLinesFor(_spec('request_atc'), 'Request Take-Off'),
          ['Requesting departure.', 'Asking the tower for takeoff.']);
    });

    test('"toggle decoupled" names the mode: no read-back', () {
      expect(replyLinesFor(_spec('toggle_decoupled'), 'toggle decoupled mode'),
          _spec('toggle_decoupled').replies);
      expect(replyLinesFor(_spec('toggle_decoupled'), 'decouple'),
          ['Decoupling.', 'Going decoupled.']);
    });
  });

  group('ReplyPicker', () {
    test('never says the line it said last for that command', () {
      final picker = ReplyPicker(random: Random(7));
      final spec = _spec('space_brake');
      var last = picker.pick(spec, 'brake');
      for (var i = 0; i < 50; i++) {
        final next = picker.pick(spec, 'brake');
        expect(next, isNot(last));
        expect(next, isIn(spec.replies));
        last = next;
      }
    });

    test('uses every line over time', () {
      final picker = ReplyPicker(random: Random(1));
      final spec = _spec('space_brake');
      final said = {for (var i = 0; i < 60; i++) picker.pick(spec, 'brake')};
      expect(said, spec.replies.toSet());
    });

    test('a single line is always said', () {
      final picker = ReplyPicker(random: Random(3));
      final spec = _spec('self_destruct');
      for (var i = 0; i < 5; i++) {
        expect(picker.pick(spec, 'self destruct'), 'Self-destruct armed.');
      }
    });

    test('remembers per command', () {
      final picker = ReplyPicker(random: Random(5));
      final brake = picker.pick(_spec('space_brake'), 'brake');
      picker.pick(_spec('afterburner'), 'boost');
      expect(picker.pick(_spec('space_brake'), 'brake'), isNot(brake));
    });

    test('a command with no lines fails loud', () {
      const empty = IntentSpec(
        action: 'empty',
        category: 'test',
        bindingIds: ['x'],
        label: 'Empty',
        keywords: ['empty'],
        replies: [],
      );
      expect(() => ReplyPicker().pick(empty, 'empty'), throwsStateError);
    });
  });

  group('ReplyPicker with a persona', () {
    final pack = PersonaPack.fromJson(File(kPersonaCatalog.first.asset).readAsStringSync());

    test('says the persona\'s read-back line for what was asked', () {
      final persona = Persona(pack, address: '', random: Random(1));
      final picker = ReplyPicker(random: Random(1), persona: () => persona);
      final said = {for (var i = 0; i < 60; i++) picker.pick(_spec('toggle_lights'), 'lights off')};
      expect(said, containsAll(['Going dark.', 'Lights off. Very stealthy.']));
      expect(said.any((l) => l == 'Lights on.'), isFalse);
    });

    test('with no persona (off) the catalogue\'s lines are said, exactly as before', () {
      final picker = ReplyPicker(random: Random(7), persona: () => null);
      final spec = _spec('space_brake');
      final said = {for (var i = 0; i < 60; i++) picker.pick(spec, 'brake')};
      expect(said, spec.replies.toSet());
    });

    test('a command the persona does not word keeps its catalogue line', () {
      final empty = PersonaPack.fromJson(
          '{"id":"e","label":"E","summary":"s","address":"x","commands":{"flight_ready":["A.","B."]},'
          '"smallTalk":{"thanks":["A.","B."]},"warnings":{"hull":{"calm":["A {n}.","B {n}."]}},'
          '"noted":["A.","B."],"lore":{"leadIns":["A.","B."],"tags":[", a.",", b."]}}');
      final picker = ReplyPicker(persona: () => Persona(empty));
      expect(picker.pick(_spec('self_destruct'), 'self destruct'), 'Self-destruct armed.');
    });
  });}
