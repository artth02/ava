import 'dart:io';

import 'package:ava/game/domain/command_address.dart';
import 'package:ava/game/domain/ship_lexicon.dart';
import 'package:flutter_test/flutter_test.dart';

final _lex = ShipLexicon.fromJson('''
{
  "generic": ["ship", "the ship"],
  "assistant": ["ava", "computer", "ai", "assistant"],
  "ships": [
    { "name": "Perseus", "aka": ["percy"] },
    { "name": "Constellation Andromeda", "aka": ["connie"] },
    { "name": "Gladius" }
  ]
}
''');

AddressParse parse(String t) => parseAddressedCommand(t, lexicon: _lex);

void main() {
  test('generic word + command', () {
    final r = parse('ship, turn on engine');
    expect(r.addressed, isTrue);
    expect(r.command, 'turn on engine');
  });

  test('ship name without comma', () {
    final r = parse('Perseus turn on light');
    expect(r.addressed, isTrue);
    expect(r.command, 'turn on light');
  });

  test('nickname with a "hey" lead-in', () {
    final r = parse('Hey Percy, turn on lights');
    expect(r.addressed, isTrue);
    expect(r.command, 'turn on lights');
  });

  test('multi-word ship name, longest call wins', () {
    final r = parse('Constellation Andromeda raise the gear');
    expect(r.addressed, isTrue);
    expect(r.command, 'raise the gear');
  });

  test('last word of a multi-word name also works', () {
    expect(parse('Andromeda lower gear').addressed, isTrue);
  });

  test('no call word -> not a command', () {
    expect(parse('turn on the lights').addressed, isFalse);
    expect(parse('raise the landing gear').addressed, isFalse);
  });

  test('call word but nothing after -> not a command', () {
    expect(parse('ship').addressed, isFalse);
    expect(parse('Perseus').addressed, isFalse);
  });

  test('fuzzy: a mis-transcribed name still lands', () {
    // "perseu" / "gladios" — one edit away
    expect(parse('perseu turn on lights').addressed, isTrue);
    expect(parse('gladios fire guns').addressed, isTrue);
  });

  test('a random name at the start is not a call', () {
    expect(parse('Kevin turn on lights').addressed, isFalse);
  });

  test('assistant name is a valid call', () {
    expect(parse('computer, turn on the ship').command, 'turn on the ship');
    expect(parse('AI turn on the ship').command, 'turn on the ship');
    expect(parse('assistant lower the gear').addressed, isTrue);
  });

  test('"ava" works as call, not just as a lead-in filler', () {
    expect(parse('ava, turn on the ship').command, 'turn on the ship');
    expect(parse('ava turn on the ship').command, 'turn on the ship');
    // still fine as a pure filler in front of a real ship name
    expect(parse('ava Perseus turn on lights').command, 'turn on lights');
  });

  group('with every real ship name', () {
    final real = ShipLexicon.fromJson(File('assets/game/data/sc_ships.json').readAsStringSync());

    test('a request or a question is not mistaken for a call', () {
      for (final t in [
        'Can you turn on lights?',
        'can you turn on the lights',
        'Could you lower the gear',
        'Where can I find tungsten?',
        'what is the fastest light fighter',
        'please open the doors',
      ]) {
        expect(parseAddressedCommand(t, lexicon: real).addressed, isFalse,
            reason: '"$t" once read "can you turn" as a ship name');
      }
    });

    test('a real call still works, and an exact call opening like a sentence too', () {
      expect(parseAddressedCommand('Ship, turn on lights', lexicon: real).command, 'turn on lights');
      expect(parseAddressedCommand('Gladius gear down', lexicon: real).command, 'gear down');
      expect(parseAddressedCommand('Glaedius gear down', lexicon: real).addressed, isTrue,
          reason: 'a near spelling of a name still counts');
    });
  });

  test('a persona\'s name opens a command like the assistant\'s name does', () {
    final themed = _lex.withCallWords(const ['thursday']);
    final r = parseAddressedCommand('Thursday, gear down', lexicon: themed);
    expect(r.addressed, isTrue);
    expect(r.command, 'gear down');
    expect(parseAddressedCommand('hey thursday lights off', lexicon: themed).command, 'lights off');
    // Without the persona it is not a call.
    expect(parseAddressedCommand('Thursday, gear down', lexicon: _lex).addressed, isFalse);
    // A weekday inside a sentence that is no command is still no command.
    expect(parseAddressedCommand('see you on Thursday', lexicon: themed).addressed, isFalse);
  });

  test('a call said last counts only after a comma', () {
    final themed = _lex.withCallWords(const ['thursday']);
    final r = parseAddressedCommand('Gear down, Thursday.', lexicon: themed);
    expect(r.addressed, isTrue);
    expect(r.command, 'Gear down');
    expect(parseAddressedCommand('lights off, thrusday', lexicon: themed).command, 'lights off');
    expect(parseAddressedCommand('gear down Thursday', lexicon: themed).addressed, isFalse);
    expect(parseAddressedCommand('gear down, Thursday', lexicon: _lex).addressed, isFalse);
    expect(parseAddressedCommand('gear down, banana', lexicon: themed).addressed, isFalse);
  });}
