/// An answer as A.V.A should say it aloud, not as the chat shows it.
///
/// The chat's text is written to be read: "~44%", "1,215 m/s", "64 SCU",
/// "S3 · 1.15x", "(Type F)". A speech engine reads those as symbols, spells
/// them, or skips them. This turns the symbols and the game's units into
/// words and the punctuation that only lays out a line into pauses; every
/// number and name stays as written (the voice reads digits well).
String spokenForm(String text) {
  var s = text;

  // An article's markup is never read out: a heading line ("# THE SIEGE") is its
  // words and a stop, in the case people say it; **bold** and *italic* are the
  // words alone.
  s = s.replaceAllMapped(RegExp(r'^[ \t]*#{1,6}[ \t]+(.+?)[ \t]*#*[ \t]*$', multiLine: true), (m) {
    var heading = m[1]!.trim();
    if (heading == heading.toUpperCase() && heading.contains(RegExp('[A-Z]'))) {
      heading = _titleCase(heading);
    }
    return RegExp(r'[.!?:;]$').hasMatch(heading) ? heading : '$heading.';
  });
  s = s.replaceAllMapped(RegExp(r'\*\*(\S(?:.*?\S)?)\*\*'), (m) => m[1]!);
  s = s.replaceAllMapped(RegExp(r'(?<![\w*])\*(\S(?:[^*\n]*?\S)?)\*(?![\w*])'), (m) => m[1]!);

  // Thousands separators: "1,593" is one number, not "1, 593".
  s = s.replaceAllMapped(RegExp(r'(?<=\d),(?=\d{3}\b)'), (_) => '');

  // A range between numbers: "2-3", "-3 to 3" stays.
  s = s.replaceAllMapped(
      RegExp(r'(\d)\s*[-–]\s*(?=\d)'), (m) => '${m[1]} to ');

  // Approximately.
  s = s.replaceAll(RegExp(r'~\s*'), 'about ');

  // "7.8k" signatures.
  s = s.replaceAllMapped(RegExp(r'(\d)k\b'), (m) => '${m[1]} thousand');

  // A number then a unit: the longest units first, so "m/s" is never "m".
  for (final (pattern, one, many) in _units) {
    s = s.replaceAllMapped(RegExp('(\\d(?:\\.\\d+)?)\\s?$pattern'), (m) {
      final number = m[1]!;
      return '$number ${number == '1' ? one : many}';
    });
  }

  // The same short forms with no number before them ("sustained DPS",
  // "the cargo in SCU"), letter by letter as pilots say them.
  s = s.replaceAllMapped(RegExp(r'\b(SCU|DPS|HP|EM|IR|CS|ETA|RPM|rpm)\b'),
      (m) => m[1]!.toUpperCase().split('').join(' '));
  s = s.replaceAll(RegExp(r'\baUEC\b'), 'A U E C');

  // Part sizes: "S3" is "size 3".
  s = s.replaceAllMapped(RegExp(r'\bS(\d{1,2})\b'), (m) => 'size ${m[1]}');

  // Layout marks are pauses: a middle dot or a dash between phrases, and an
  // aside in brackets.
  s = s.replaceAll(RegExp(r'\s*[·—–]\s*'), ', ');
  s = s.replaceAll(RegExp(r'\s*\(\s*'), ', ');
  s = s.replaceAll(RegExp(r'\s*\)'), ',');

  // Tidy what the swaps left: ",." → ".", ", ," → ",", doubled spaces.
  s = s.replaceAll(RegExp(r',\s*(?=[.!?;:])'), '');
  s = s.replaceAll(RegExp(r',(\s*,)+'), ',');
  s = s.replaceAll(RegExp(r',(?=\S)'), ', ');
  s = s.replaceAll(RegExp(r'\s{2,}'), ' ');
  s = s.replaceAll(RegExp(r',\s*$'), '');
  return s.trim();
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

/// (pattern after the number, singular, plural). Checked in this order.
const List<(String, String, String)> _units = [
  (r'km/s\b', 'kilometer per second', 'kilometers per second'),
  (r'Mm/s\b', 'megameter per second', 'megameters per second'),
  (r'm/s\b', 'meter per second', 'meters per second'),
  (r'°/s', 'degree per second', 'degrees per second'),
  (r'°C', 'degree Celsius', 'degrees Celsius'),
  (r'°', 'degree', 'degrees'),
  (r'%', 'percent', 'percent'),
  (r'HP/s\b', 'H P per second', 'H P per second'),
  (r'HP\b', 'H P', 'H P'),
  (r'REM/s\b', 'rem per second', 'rem per second'),
  (r'REM\b', 'rem', 'rem'),
  (r'µSCU\b', 'micro S C U', 'micro S C U'),
  (r'SCU\b', 'S C U', 'S C U'),
  (r'aUEC\b', 'A U E C', 'A U E C'),
  (r'rpm\b', 'R P M', 'R P M'),
  (r'kg\b', 'kilogram', 'kilograms'),
  (r'km\b', 'kilometer', 'kilometers'),
  (r'm\b', 'meter', 'meters'),
  (r'x\b', 'times', 'times'),
  (r'×', 'times', 'times'),
  (r'min\b', 'minute', 'minutes'),
  (r's\b', 'second', 'seconds'),
];
