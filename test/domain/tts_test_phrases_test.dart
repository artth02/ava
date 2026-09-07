import 'package:ava/domain/entities/assistant_language.dart';
import 'package:ava/domain/tts_test_phrases.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every assistant language has 1-5 non-empty sample phrases', () {
    for (final lang in AssistantLanguage.values) {
      final list = testPhrasesFor(lang.iso6391);
      expect(list, isNotEmpty, reason: lang.tag);
      expect(list.length, lessThanOrEqualTo(5), reason: lang.tag);
      expect(list.every((s) => s.trim().length > 10), isTrue, reason: lang.tag);
      expect(list.toSet().length, list.length, reason: 'dupes in ${lang.tag}');
    }
  });

  test('unknown language falls back to English', () {
    expect(testPhrasesFor('xx'), same(kTtsTestPhrases['en']));
  });
}
