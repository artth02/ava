import 'package:ava/domain/command_address.dart';
import 'package:ava/domain/entities/voice_intent.dart';
import 'package:ava/domain/ship_lexicon.dart';
import 'package:flutter_test/flutter_test.dart';

final _lex = ShipLexicon.fromJson('''
{
  "generic": { "en": ["ship", "the ship"], "pt": ["nave", "a nave"] },
  "assistant": ["ava", "computer", "ai", "assistant"],
  "ships": [
    { "name": "Perseus", "aka": ["percy"] },
    { "name": "Constellation Andromeda", "aka": ["connie"] },
    { "name": "Gladius" }
  ]
}
''');

AddressParse parse(String t, [IntentLanguage l = IntentLanguage.en]) =>
    parseAddressedCommand(t, language: l, lexicon: _lex);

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

  test('English ship name is recognised under the pt model', () {
    final r = parse('Perseus liga as luzes', IntentLanguage.pt);
    expect(r.addressed, isTrue);
    expect(r.command, 'liga as luzes');
  });

  test('portuguese generic word', () {
    expect(parse('nave, ligar motor', IntentLanguage.pt).addressed, isTrue);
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
}
