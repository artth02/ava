/// When a passage found by similarity alone may answer a question.
library;

import '../../../core/text/normalize.dart';

/// Whether a passage titled [title] answers [question], a question in which
/// nothing resolved to a ship, item, commodity or place: at least half of
/// the title's words (3+ letters, not "the"/"and"/"for") are words of the
/// question, and two of them when the title has two or more, so one shared
/// common word isn't enough ("who polices the empire?" is not about the
/// "Xi'an Empire"). "Who are the Vanduul?" → "Vanduul"; "Tell me about the
/// Messer Era" → "Messer Era"; "What are my blueprints?" is not about "Code
/// Blue Apparel" (whole words: "blueprints" is not "blue"), though the
/// embedding model split it into "blue" + "print" and scored the two 0.38.
///
/// Similarity alone never qualifies a passage. Measured on the real corpus
/// (2026-09-27): questions that named their subject scored 0.63-0.74 with
/// the right article on top, but unrelated questions reached 0.50 ("what's
/// my ship?" → the Idris-M) and questions that described their subject
/// without naming it scored 0.43-0.56 with the wrong article on top as often
/// as the right one ("who polices the empire?" → the Xi'an Empire). No score
/// separates them, so an answer must name what it is about.
bool passageAnswers({required String title, required String question}) {
  final words = _contentWords(title);
  if (words.isEmpty) return false;
  final asked = normalizeName(question).split(' ').toSet();
  final covered = words.where(asked.contains).length;
  return covered >= (words.length < 2 ? 1 : 2) && covered * 2 >= words.length;
}

const _kFillerWords = {'the', 'and', 'for', 'of', 'in', 'on', 'at', 'to'};

List<String> _contentWords(String title) => [
      for (final w in normalizeName(title).split(' '))
        if (w.length >= 3 && !_kFillerWords.contains(w)) w,
    ];
