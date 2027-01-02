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
  final asked = _plain(question).split(' ').toSet();
  final covered = words.where(asked.contains).length;
  return covered >= (words.length < 2 ? 1 : 2) && covered * 2 >= words.length;
}

/// Place kinds said after a name ("the Stanton system"): a title that adds only
/// these to a place's name is that place, not an article about something else.
const _kPlaceNouns = {
  'system', 'planet', 'moon', 'belt', 'station', 'city', 'outpost', 'gateway',
  'field', 'cluster', 'region', 'sector',
};

/// Whether [title] is an article the question names in full, of which the
/// place(s) it resolved to ([placeNames]) are only a word or two: "How did the
/// Siege of Tiber end?" names the article "Siege of Tiber" and merely contains
/// the system Tiber. The structured place answer would be the wrong one, so the
/// article answers. Holds when the title has two or more words, the question
/// says every one of them, each place's words are part of the title, and what
/// the title adds to them is more than a place noun ("Tiber System" stays the
/// system; "Siege of Tiber" is the siege).
bool articleNamedOverPlace({
  required String title,
  required String question,
  required Iterable<String> placeNames,
}) {
  final words = _contentWords(title);
  if (words.length < 2 || placeNames.isEmpty) return false;
  final asked = _plain(question).split(' ').toSet();
  if (!words.every(asked.contains)) return false;
  final inPlaces = <String>{};
  for (final name in placeNames) {
    final own = _wordsOf(name);
    if (own.isEmpty || !own.every(words.contains)) return false;
    inPlaces.addAll(own);
  }
  final extra = words.where((w) => !inPlaces.contains(w));
  return extra.isNotEmpty && !extra.every(_kPlaceNouns.contains);
}

/// The least similarity a short-name match needs: measured on the real corpus,
/// "Who is the Imperator?" scores 0.60 against its article, "What are the
/// trials?" 0.42 against "Messer Era War Crimes Trials" (2026-12-27).
const kShortNameMinScore = 0.5;

/// Whether a long title's last word, said alone, is what [question] asks about:
/// "Who is the Imperator?" → "United Empire of Earth Imperator". A title of
/// three or more words usually ends on the short name people use; one of two
/// does not ("who polices the empire?" is not about the "Xi'an Empire"). It
/// holds only when no other of [others] (the titles found alongside) has the
/// word, so a word several articles share names none of them, and only at a
/// similarity [score] of [kShortNameMinScore] or more.
bool passageShortName({
  required String title,
  required String question,
  required Iterable<String> others,
  required double score,
}) {
  final words = _contentWords(title);
  if (words.length < 3 || score < kShortNameMinScore) return false;
  final last = words.last;
  if (!_plain(question).split(' ').contains(last)) return false;
  return !others.any((t) => _contentWords(t).contains(last));
}

const _kFillerWords = {'the', 'and', 'for', 'of', 'in', 'on', 'at', 'to'};

/// A title's words as people say them: an alias in brackets ("Xi'an Empire
/// (SaoXy'an)") is no part of the name, unless it is all there is.
List<String> _contentWords(String title) {
  final plain = title.replaceAll(RegExp(r'\([^)]*\)'), ' ');
  final words = _wordsOf(plain);
  return words.isNotEmpty ? words : _wordsOf(title);
}

List<String> _wordsOf(String text) => [
      for (final w in _plain(text).split(' '))
        if (w.length >= 3 && !_kFillerWords.contains(w)) w,
    ];

/// [text] as words, an apostrophe joining rather than splitting ("Xi'an" is
/// "xian", not "xi" and "an", which are too short to count).
String _plain(String text) => normalizeName(text.replaceAll(RegExp(r"['’]"), ''));
