import 'dart:typed_data';

/// One sentence to synthesise on its own, and the silence to leave after it.
class SpeechSegment {
  const SpeechSegment(this.text, this.pauseAfter, {this.rises = false});

  final String text;

  /// Zero after the last sentence.
  final Duration pauseAfter;

  /// A yes/no question, said with English's rise at the end ([asksYesNo]).
  final bool rises;

  SpeechSegment withoutPause() => SpeechSegment(text, Duration.zero, rises: rises);

  @override
  String toString() =>
      'SpeechSegment("$text", ${pauseAfter.inMilliseconds} ms${rises ? ', rises' : ''})';
}

/// The pause a person leaves after a statement ("Gear down.") …
const kSentencePause = Duration(milliseconds: 480);

/// … and after a question, a little longer, the way a question waits.
const kQuestionPause = Duration(milliseconds: 650);

/// Where a sentence ends: `.`, `!`, `?` or `…` (closing quotes or brackets
/// may follow), then space, then what starts a sentence. "1.5" and "v1.2"
/// stay whole; so does an abbreviation's dot ([_endsInAbbreviation]).
final _sentenceEnd = RegExp('([.!?\u2026]+)["\u201d\')\\]]*\\s+(?=["\u201c(]?[A-Z0-9])');

/// Splits [text] into sentences, each with the pause that should follow it.
///
/// A synthesiser handed several sentences at once runs them together: Kokoro
/// leaves almost no gap at a full stop. Spoken one at a time, each sentence
/// also gets its own closing intonation, and the pause is ours to set.
List<SpeechSegment> splitForSpeech(String text) {
  final out = <SpeechSegment>[];
  var start = 0;
  for (final m in _sentenceEnd.allMatches(text)) {
    if (m[1] == '.' && _endsInAbbreviation(text.substring(start, m.start))) continue;
    final sentence = text.substring(start, m.end).trim();
    if (sentence.isNotEmpty) {
      final question = m[1]!.contains('?');
      out.add(SpeechSegment(sentence, question ? kQuestionPause : kSentencePause,
          rises: question && asksYesNo(sentence)));
    }
    start = m.end;
  }
  final rest = text.substring(start).trim();
  if (rest.isNotEmpty) {
    out.add(SpeechSegment(rest, Duration.zero,
        rises: rest.endsWith('?') && asksYesNo(rest)));
  }
  if (out.isNotEmpty && out.last.pauseAfter != Duration.zero) {
    out[out.length - 1] = out.last.withoutPause();
  }
  return out;
}

/// Whether [question] asks for a yes or a no ("Want me to pop flares?",
/// "Is the Arrow faster?"), the kind English ends rising. A question opening
/// on a question word ("Where can I mine iron?") or offering a choice ("A
/// type or a mission giver?") ends falling, as a statement does.
bool asksYesNo(String question) {
  final words = RegExp(r"[a-z']+")
      .allMatches(question.toLowerCase())
      .map((m) => m[0]!)
      .skipWhile(_leadIns.contains)
      .toList();
  if (words.isEmpty) return false;
  if (_questionWords.contains(words.first.replaceAll(RegExp(r"'.*$"), ''))) {
    return false;
  }
  return !words.contains('or');
}

const _questionWords = {
  'what', 'where', 'which', 'who', 'whom', 'whose', 'why', 'when', 'how',
};

/// Words that open a question without changing its kind ("So, where …?").
const _leadIns = {'and', 'so', 'then', 'ok', 'okay', 'well', 'but', 'now', 'right'};

/// A dot after these is not the end of a sentence ("Mk. II", "Dr. Ellis").
const _abbreviations = {'mk', 'mr', 'mrs', 'ms', 'dr', 'st', 'vs', 'no', 'approx', 'etc'};

/// Whether [before] ends on an abbreviation or a single letter (an initial).
bool _endsInAbbreviation(String before) {
  final word = RegExp(r'([A-Za-z]+)$').firstMatch(before)?[1];
  if (word == null) return false;
  return word.length == 1 || _abbreviations.contains(word.toLowerCase());
}

/// [parts] played back to back, each followed by its silence. [speed] (1 =
/// natural pace) shortens or lengthens the silences like it does the speech.
Float32List joinWithPauses(
  List<(Float32List samples, Duration pauseAfter)> parts, {
  required int sampleRate,
  double speed = 1.0,
}) {
  if (speed <= 0) throw ArgumentError.value(speed, 'speed', 'must be positive');
  int silence(Duration d) => (d.inMicroseconds * sampleRate / 1e6 / speed).round();
  final total =
      parts.fold<int>(0, (n, p) => n + p.$1.length + silence(p.$2));
  final out = Float32List(total); // zero-filled: the gaps are silent already
  var at = 0;
  for (final (samples, pause) in parts) {
    out.setAll(at, samples);
    at += samples.length + silence(pause);
  }
  return out;
}
