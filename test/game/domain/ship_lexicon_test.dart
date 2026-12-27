import 'dart:io';

import 'package:ava/game/domain/ship_lexicon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the bundled sc_ships.json parses and has a broad roster', () {
    final json = File('assets/game/data/sc_ships.json').readAsStringSync();
    final lex = ShipLexicon.fromJson(json);
    expect(lex.size, greaterThan(150));

    // generic word, a full name, a nickname, a trailing word
    expect(lex.isCall('ship'), isTrue);
    expect(lex.isCall('perseus'), isTrue);
    expect(lex.isCall('percy'), isTrue);
    expect(lex.isCall('andromeda'), isTrue);
    expect(lex.isCall('cutlass black'), isTrue);

    // roster additions from the manufacturer roster
    expect(lex.isCall('lightning'), isTrue);
    expect(lex.isCall('vindicator'), isTrue);
    expect(lex.isCall('mantis'), isTrue);
  });

  test('generic trim words are not call tokens', () {
    final lex = ShipLexicon.fromJson(
      '{"generic":["ship"],"ships":['
      '{"name":"Retaliator Base"},{"name":"Gladius Pirate Edition"},'
      '{"name":"C8X Pisces Expedition"}]}',
    );
    expect(lex.isCall('base'), isFalse);
    expect(lex.isCall('edition'), isFalse);
    expect(lex.isCall('expedition'), isFalse);
    // the real name still resolves
    expect(lex.isCall('retaliator base'), isTrue);
  });

  test('does not match arbitrary words', () {
    final lex = ShipLexicon.fromJson(
      '{"generic":["ship"],"ships":[{"name":"Gladius"}]}',
    );
    expect(lex.isCall('turn'), isFalse);
    expect(lex.isCall('engine'), isFalse);
    expect(lex.isCall('the'), isFalse);
  });

  test('withCallWords adds a name that answers to the call, and changes nothing without one', () {
    final base = ShipLexicon.fromJson('{"generic":["ship"],"assistant":["ava"],"ships":[{"name":"Gladius"}]}');
    expect(base.isCall('thursday'), isFalse);
    expect(identical(base.withCallWords(const []), base), isTrue);

    final themed = base.withCallWords(const ['Thursday']);
    expect(themed.isCall('thursday'), isTrue);
    expect(themed.isExactCall('Thursday'), isTrue);
    expect(themed.isCall('thursdey'), isTrue, reason: 'a near spelling, like every name');
    expect(themed.isCall('ava'), isTrue);
    expect(themed.callWords, contains('thursday'), reason: 'the speech engine is biased towards it');
    // The original is not changed.
    expect(base.isCall('thursday'), isFalse);
  });}
