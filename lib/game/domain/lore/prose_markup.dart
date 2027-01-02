/// An article's markup as plain words, for the chat and the voice alike.
library;

/// [text] without the markdown an article carries: a heading line ("# THE
/// SIEGE") is its words and a stop, in the case people say it, and `**bold**`
/// and `*italic*` are the words alone. A `#` that is no heading ("Ship #1") and
/// a multiplication sign ("5 * 3") stay as they are.
String plainProse(String text) {
  var s = text.replaceAllMapped(
      RegExp(r'^[ \t]*#{1,6}[ \t]+(.+?)[ \t]*#*[ \t]*$', multiLine: true), (m) {
    var heading = m[1]!.trim();
    if (heading == heading.toUpperCase() && heading.contains(RegExp('[A-Z]'))) {
      heading = _titleCase(heading);
    }
    return RegExp(r'[.!?:;]$').hasMatch(heading) ? heading : '$heading.';
  });
  s = s.replaceAllMapped(RegExp(r'\*\*(\S(?:.*?\S)?)\*\*'), (m) => m[1]!);
  s = s.replaceAllMapped(
      RegExp(r'(?<![\w*])\*(\S(?:[^*\n]*?\S)?)\*(?![\w*])'), (m) => m[1]!);
  return s;
}

const _lowerWords = {'a', 'an', 'the', 'of', 'and', 'in', 'on', 'at', 'to', 'for', 'or'};

/// "SIEGE OF TIBER" as "Siege of Tiber": a voice may spell out a word in capitals.
String _titleCase(String s) {
  final words = s.toLowerCase().split(' ');
  return [
    for (final (i, w) in words.indexed)
      if (w.isEmpty || (i > 0 && _lowerWords.contains(w))) w else '${w[0].toUpperCase()}${w.substring(1)}',
  ].join(' ');
}
