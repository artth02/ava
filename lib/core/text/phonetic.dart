/// A compact phonetic key for recovering STT homophone confusion
/// ("landing queer" → "gear", "quantum" → "quantom").
///
/// Not a full Double Metaphone — a pragmatic reduction: digraph rules, a
/// consonant class map, vowels dropped after the first character, runs
/// collapsed. Two strings that sound alike collapse to the same key.
String phoneticKey(String input) {
  var s = input.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  if (s.isEmpty) return '';

  // Digraphs first (order matters).
  s = s
      .replaceAll('sch', 'sk')
      .replaceAll('sh', 'x')
      .replaceAll('ch', 'x')
      .replaceAll('ph', 'f')
      .replaceAll('th', '0')
      .replaceAll('wh', 'w')
      .replaceAll('qu', 'kw')
      .replaceAll('ck', 'k')
      .replaceAll('gh', 'g')
      .replaceAll('kn', 'n')
      .replaceAll('gn', 'n')
      .replaceAll('wr', 'r');
  if (s.endsWith('mb')) s = '${s.substring(0, s.length - 2)}m';

  final first = s[0];
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    final mapped = switch (c) {
      'c' => 'k',
      'q' => 'k',
      'x' => 'ks',
      'z' => 's',
      'v' => 'f',
      'j' => 'x',
      'a' || 'e' || 'i' || 'o' || 'u' => i == 0 ? c : '',
      'y' || 'w' || 'h' => i == 0 ? c : '',
      _ => c,
    };
    buf.write(mapped);
  }

  // Collapse consecutive duplicates.
  final raw = buf.toString();
  final out = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    if (i == 0 || raw[i] != raw[i - 1]) out.write(raw[i]);
  }
  final key = out.toString();
  return key.isEmpty ? first : key;
}
