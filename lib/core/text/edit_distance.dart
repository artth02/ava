/// Levenshtein edit distance, short-circuiting once it provably exceeds [max].
///
/// Returns `max + 1` as a sentinel when the real distance is greater than
/// [max] — callers that only need a yes/no within budget can compare
/// `<= max`.
int levenshtein(String a, String b, {int max = 1 << 30}) {
  final n = a.length, m = b.length;
  if ((n - m).abs() > max) return max + 1;
  if (n == 0) return m <= max ? m : max + 1;
  if (m == 0) return n <= max ? n : max + 1;

  var prev = List<int>.generate(m + 1, (i) => i);
  var cur = List<int>.filled(m + 1, 0);
  for (var i = 1; i <= n; i++) {
    cur[0] = i;
    var rowMin = cur[0];
    for (var j = 1; j <= m; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final del = prev[j] + 1;
      final ins = cur[j - 1] + 1;
      final sub = prev[j - 1] + cost;
      cur[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      if (cur[j] < rowMin) rowMin = cur[j];
    }
    if (rowMin > max) return max + 1;
    final tmp = prev;
    prev = cur;
    cur = tmp;
  }
  return prev[m];
}

/// Similarity of [a] and [b] in `0..1` (1 = identical), from edit distance
/// normalised by the longer string.
double similarity(String a, String b) {
  if (a.isEmpty && b.isEmpty) return 1;
  final longer = a.length >= b.length ? a.length : b.length;
  if (longer == 0) return 1;
  return 1 - levenshtein(a, b) / longer;
}
