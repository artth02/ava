import 'package:ava/core/text/edit_distance.dart';
import 'package:ava/core/text/phonetic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('levenshtein', () {
    test('basic distances', () {
      expect(levenshtein('gear', 'gear'), 0);
      expect(levenshtein('gear', 'gears'), 1);
      expect(levenshtein('', 'abc'), 3);
    });
    test('short-circuits past max', () {
      expect(levenshtein('abcdef', 'uvwxyz', max: 2), 3);
    });
    test('similarity is normalised', () {
      expect(similarity('landing gear', 'landing gear'), 1);
      expect(similarity('landing gear', 'landing gears'), greaterThan(0.9));
      expect(similarity('quantum', 'quantanium'), lessThan(0.75));
    });
  });

  group('phoneticKey', () {
    test('vowel-swap collisions', () {
      expect(phoneticKey('quantum'), phoneticKey('quantom'));
      expect(phoneticKey('shields'), phoneticKey('sheelds'));
      expect(phoneticKey('afterburner'), phoneticKey('afterburnor'));
    });
    test('distinct words stay distinct', () {
      expect(phoneticKey('what') == phoneticKey('chat'), isFalse);
      expect(phoneticKey('engine') == phoneticKey('quantum'), isFalse);
    });
  });
}
