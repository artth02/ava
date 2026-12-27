import 'dart:math';
import 'dart:convert';
import 'dart:io';

import 'package:ava/domain/small_talk.dart';
import 'package:ava/game/domain/command_reply.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:ava/game/domain/persona/persona.dart';
import 'package:ava/game/domain/persona/persona_catalog.dart';
import 'package:ava/game/domain/persona/persona_pack.dart';
import 'package:ava/game/domain/telemetry/spoken_warnings.dart';
import 'package:flutter_test/flutter_test.dart';

PersonaPack _load(PersonaEntry e) => PersonaPack.fromJson(File(e.asset).readAsStringSync());

Map<String, Object?> _minimal() => {
      'id': 'x',
      'label': 'X',
      'summary': 's',
      'address': 'chief',
      'commands': {
        'flight_ready': ['One.', 'Two.']
      },
      'smallTalk': {
        'thanks': ['One.', 'Two.']
      },
      'warnings': {
        'hull': {
          'calm': ['One {n}.', 'Two {n}.']
        }
      },
      'noted': ['One.', 'Two.'],
      'lore': {
        'leadIns': ['One.', 'Two.'],
        'tags': [', one.', ', two.']
      },
    };

PersonaPack _pack(void Function(Map<String, Object?> json) change) {
  final json = _minimal();
  change(json);
  return PersonaPack.fromJson(jsonEncode(json));
}

void main() {
  group('every bundled persona', () {
    for (final entry in kPersonaCatalog) {
      group(entry.id, () {
        late PersonaPack pack;
        setUpAll(() => pack = _load(entry));

        test('loads and carries its own id', () => expect(pack.id, entry.id));

        test('words every command of the catalogue, and only real ones', () {
          expect(pack.commands.keys.toSet(), kIntentByAction.keys.toSet());
        });

        test('read-backs are keyed by the first phrase of a real catalogue read-back', () {
          for (final MapEntry(:key, :value) in pack.commands.entries) {
            final keys = {for (final (phrases, _) in kIntentByAction[key]!.readBacks) phrases.first};
            for (final phrase in value.readBacks.keys) {
              expect(keys, contains(phrase), reason: '$key: "$phrase"');
            }
            // A command with read-backs words each of them.
            if (keys.isNotEmpty) expect(value.readBacks.keys.toSet(), keys, reason: key);
          }
        });

        test('keeps the meaning of a read-back (off says off, on says on)', () {
          bool says(String key, String phrase, RegExp word) =>
              pack.commands[key]!.readBacks[phrase]!.plain.every(word.hasMatch);
          expect(says('toggle_lights', 'off', RegExp(r'dark|off', caseSensitive: false)), isTrue);
          expect(says('toggle_landing_gear', 'up', RegExp(r'\bup\b|tucking|wheels in', caseSensitive: false)), isTrue);
          expect(says('toggle_shields', 'down', RegExp(r'down|dropping', caseSensitive: false)), isTrue);
        });

        test('words every kind of small talk', () {
          expect(pack.smallTalk.keys.toSet(), {for (final k in SmallTalk.values) k.name});
        });

        test('every slot has at least two plain lines, and a plain one for each tone', () {
          for (final MapEntry(:key, :value) in pack.commands.entries) {
            for (final set in [?value.all, ...value.readBacks.values]) {
              expect(set.plain.length, greaterThanOrEqualTo(kMinPlainLines), reason: key);
            }
          }
          for (final set in pack.smallTalk.values) {
            expect(set.plain.length, greaterThanOrEqualTo(kMinPlainLines));
          }
        });

        test('no line claims a state the catalogue does not (toggles stay neutral)', () {
          // A bare toggle ("*") must not say it ended up on or off.
          const toggles = ['toggle_power', 'toggle_vtol', 'toggle_wings', 'toggle_cruise_control', 'toggle_shields'];
          for (final action in toggles) {
            for (final line in pack.commands[action]!.all!.plain) {
              expect(line.toLowerCase(), isNot(matches(RegExp(r'\b(up|down|on|off|in|out)\b\.?$'))), reason: line);
            }
          }
        });

        test('a warning is worded for every kind the watch can raise, each tone a pick can ask for', () {
          final persona = Persona(pack, random: _Seq());
          for (final key in WarningKey.values) {
            if (key == WarningKey.destination) continue;
            for (final level in [1, 2]) {
              for (final tone in WarningTone.values) {
                final said = persona.warning((
                  key: key,
                  line: 'standard',
                  urgent: false,
                  level: level,
                  tone: tone,
                  args: const {
                    'n': '20', 'fuel': 'hydrogen', 'system': 'shield', 'word': 'cold',
                    'time': '2 minutes', 'place': 'Crusader',
                  },
                ));
                // A level this kind never reaches has no line: the standard one is said.
                if (level == 2 && !pack.warnings.containsKey('${_slot(key)}:2') && pack.warnings.containsKey(_slot(key))) {
                  continue;
                }
                expect(said, isNotNull, reason: '${key.name} level $level ${tone.name}');
                expect(said, isNot(contains('{')), reason: said);
              }
            }
          }
        });

        test('a sharp warning never uses the address', () {
          for (final MapEntry(:key, :value) in pack.warnings.entries) {
            expect(value[WarningTone.sharp]?.addressed ?? const [], isEmpty, reason: key);
          }
        });

        test('its voice tuning is within what the speaker accepts', () {
          expect(pack.voice.speed, inInclusiveRange(0.5, 2.0));
          expect(pack.voice.pitch, inInclusiveRange(-3.0, 3.0));
        });
      });
    }
  });

  group('a pack file that is wrong fails loudly', () {
    test('a slot with one plain line', () {
      expect(() => _pack((j) => (j['commands'] as Map)['flight_ready'] = ['Only one.']), throwsFormatException);
    });
    test('an addressed line without {address}', () {
      expect(() => _pack((j) => (j['commands'] as Map)['flight_ready'] = ['One.', 'Two.', '@No place.']),
          throwsFormatException);
    });
    test('a plain line using {address}', () {
      expect(() => _pack((j) => (j['commands'] as Map)['flight_ready'] = ['One.', 'Two {address}.']),
          throwsFormatException);
    });
    test('an unknown tone', () {
      expect(() => _pack((j) => (j['warnings'] as Map)['hull'] = {'loud': ['One.', 'Two.']}), throwsFormatException);
    });
    test('a sharp line that addresses the pilot', () {
      expect(() => _pack((j) => (j['warnings'] as Map)['hull'] = {'sharp': ['@Hull, {address}!']}),
          throwsFormatException);
    });
    test('not JSON, not an object, a missing section, a voice out of range', () {
      expect(() => PersonaPack.fromJson('nope'), throwsFormatException);
      expect(() => PersonaPack.fromJson('[]'), throwsFormatException);
      expect(() => _pack((j) => j.remove('smallTalk')), throwsFormatException);
      expect(() => _pack((j) => j['voice'] = {'speed': 5.0}), throwsFormatException);
      expect(() => _pack((j) => j['voice'] = {'pitch': 9.0}), throwsFormatException);
    });
    test('a minimal pack is fine', () => expect(_pack((_) {}).id, 'x'));
  });

  test('the call words of a pack are plain words, and a bad list fails', () {
    expect(_pack((j) => j['callWords'] = ['  chief ']).callWords, ['chief']);
    expect(_pack((_) {}).callWords, isEmpty);
    expect(() => _pack((j) => j['callWords'] = ['']), throwsFormatException);
    expect(() => _pack((j) => j['callWords'] = 'thursday'), throwsFormatException);
    expect(_load(kPersonaCatalog.first).callWords, ['thursday']);
  });
  test('readBackKeyFor finds the entry replyLinesFor would use', () {
    final gear = kIntentByAction['toggle_landing_gear']!;
    expect(readBackKeyFor(gear, 'gear down'), 'down');
    expect(readBackKeyFor(gear, 'raise the landing gear'), 'up');
    expect(readBackKeyFor(gear, 'landing gear'), isNull);
  });
}

/// The pack's slot name for [key], as [Persona] words it.
String _slot(WarningKey key) => switch (key) {
      WarningKey.hydrogen || WarningKey.quantumFuel => 'fuel',
      WarningKey.shieldFault ||
      WarningKey.powerFault ||
      WarningKey.weaponFault ||
      WarningKey.thrusterFault ||
      WarningKey.coolingFault ||
      WarningKey.quantumFault ||
      WarningKey.radarFault =>
        'fault',
      WarningKey.tooCold || WarningKey.tooHot => 'temperature',
      _ => key.name,
    };

/// Walks through 0, 1, 2, … so a test can see every choice.
class _Seq implements Random {
  int _i = 0;
  @override
  int nextInt(int max) => _i++ % max;
  @override
  bool nextBool() => (_i++).isEven;
  @override
  double nextDouble() => 0.5;
}
