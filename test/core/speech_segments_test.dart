import 'dart:typed_data';

import 'package:ava/core/audio/speech_segments.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> _texts(String s) => splitForSpeech(s).map((e) => e.text).toList();

void main() {
  group('splitForSpeech', () {
    test('one sentence per segment, a pause after each but the last', () {
      final s = splitForSpeech('Gear down. Bringing us in nice and slow.');
      expect(s.map((e) => e.text), ['Gear down.', 'Bringing us in nice and slow.']);
      expect(s.first.pauseAfter, kSentencePause);
      expect(s.last.pauseAfter, Duration.zero);
    });

    test('a question waits a little longer', () {
      final s = splitForSpeech(
          "Heads up, three contacts closing fast at two o'clock. Want me to pop flares?");
      expect(s, hasLength(2));
      expect(s.first.pauseAfter, kSentencePause);

      final q = splitForSpeech('Want me to pop flares? Say the word.');
      expect(q.first.pauseAfter, kQuestionPause);
      expect(kQuestionPause, greaterThan(kSentencePause));
    });

    test('commas stay inside a sentence', () {
      expect(_texts('Copy that, shields to the front and more power to the guns.'),
          ['Copy that, shields to the front and more power to the guns.']);
    });

    test('decimals and versions are not sentence ends', () {
      expect(_texts('Quantum drive at 1.5 times. Patch v4.10 is live.'),
          ['Quantum drive at 1.5 times.', 'Patch v4.10 is live.']);
    });

    test('an abbreviation or an initial is not a sentence end', () {
      expect(_texts('The F7C Hornet Mk. II is fast. Dr. Ellis agrees.'),
          ['The F7C Hornet Mk. II is fast.', 'Dr. Ellis agrees.']);
      expect(_texts('Ask J. Smith. He knows.'), ['Ask J. Smith.', 'He knows.']);
    });

    test('a number may start the next sentence; a lowercase word does not', () {
      expect(_texts('Done. 32 SCU left.'), ['Done.', '32 SCU left.']);
      expect(_texts('Stanton etc. and more'), ['Stanton etc. and more']);
    });

    test('closing quotes and brackets stay with their sentence', () {
      expect(_texts('She said "go." Then we went.'), ['She said "go."', 'Then we went.']);
      expect(_texts('Iron (mostly ore.) Next one.'), ['Iron (mostly ore.)', 'Next one.']);
    });

    test('exclamations and ellipses end sentences', () {
      expect(_texts('Punch it! Burners lit… Hold on.'),
          ['Punch it!', 'Burners lit…', 'Hold on.']);
    });

    test('no final stop, extra spaces, or nothing at all', () {
      expect(_texts('Ping out'), ['Ping out']);
      expect(_texts('  Gear down.   Gear up.  '), ['Gear down.', 'Gear up.']);
      expect(splitForSpeech('   '), isEmpty);
      expect(splitForSpeech(''), isEmpty);
    });
  });

  group('joinWithPauses', () {
    test('puts the given silence between the parts, none after the last', () {
      final a = Float32List.fromList([0.5, 0.5]);
      final b = Float32List.fromList([-0.5]);
      final out = joinWithPauses([
        (a, const Duration(milliseconds: 2)),
        (b, Duration.zero),
      ], sampleRate: 1000);
      expect(out, [0.5, 0.5, 0, 0, -0.5]);
    });

    test('a faster pace shortens the silence like the speech', () {
      final a = Float32List.fromList([1]);
      final slow = joinWithPauses([(a, const Duration(milliseconds: 400)), (a, Duration.zero)],
          sampleRate: 1000);
      final fast = joinWithPauses([(a, const Duration(milliseconds: 400)), (a, Duration.zero)],
          sampleRate: 1000, speed: 2);
      expect(slow.length, 1 + 400 + 1);
      expect(fast.length, 1 + 200 + 1);
    });

    test('a pace of zero or less fails loud', () {
      expect(() => joinWithPauses(const [], sampleRate: 1000, speed: 0), throwsArgumentError);
    });
  });

  group('asksYesNo', () {
    test('yes/no questions rise', () {
      for (final q in [
        'Want me to pop flares?',
        'Is the Arrow faster than the Gladius?',
        'Shall I pop flares?',
        'So, do you want the closest spots?',
        'Ready?',
      ]) {
        expect(asksYesNo(q), isTrue, reason: q);
      }
    });

    test('question-word and choice questions fall, as English says them', () {
      for (final q in [
        'Where can I mine iron?',
        'Which size?',
        "What's the fastest ship?",
        'And how about Nyx?',
        'Want a type, a mission giver or the 8 you start with?',
      ]) {
        expect(asksYesNo(q), isFalse, reason: q);
      }
    });

    test('splitForSpeech marks only the yes/no questions to rise', () {
      final s = splitForSpeech(
          'Three contacts. Want me to pop flares? Which size? Copy.');
      expect(s.map((e) => e.rises), [false, true, false, false]);
      expect(splitForSpeech('Want me to pop flares?').single.rises, isTrue);
    });
  });
}
