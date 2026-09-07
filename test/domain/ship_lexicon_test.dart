import 'dart:io';

import 'package:ava/domain/entities/voice_intent.dart';
import 'package:ava/domain/ship_lexicon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the bundled sc_ships.json parses and has a broad roster', () {
    final json = File('assets/data/sc_ships.json').readAsStringSync();
    final lex = ShipLexicon.fromJson(json);
    expect(lex.size, greaterThan(150));

    // generic word, a full name, a nickname, a trailing word
    expect(lex.isCall('ship', IntentLanguage.en), isTrue);
    expect(lex.isCall('nave', IntentLanguage.pt), isTrue);
    expect(lex.isCall('perseus', IntentLanguage.en), isTrue);
    expect(lex.isCall('percy', IntentLanguage.en), isTrue);
    expect(lex.isCall('andromeda', IntentLanguage.pt), isTrue);
    expect(lex.isCall('cutlass black', IntentLanguage.en), isTrue);
  });

  test('does not match arbitrary words', () {
    final lex = ShipLexicon.fromJson(
      '{"generic":{"en":["ship"],"pt":[]},"ships":[{"name":"Gladius"}]}',
    );
    expect(lex.isCall('turn', IntentLanguage.en), isFalse);
    expect(lex.isCall('engine', IntentLanguage.en), isFalse);
    expect(lex.isCall('the', IntentLanguage.en), isFalse);
  });
}
