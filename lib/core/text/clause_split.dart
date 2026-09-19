final _clauseBoundary = RegExp(r'\s*(?:,|\band\b|\bthen\b)\s*', caseSensitive: false);

/// Splits an English utterance into individual command clauses on commas and
/// standalone "and"/"then" (word-boundary, so "stand by" / "handbrake" don't
/// split). Used to turn "request take off, turn on lights and turn on
/// quantum" into three separately-resolvable commands. A phrase with no such
/// separator (e.g. "get ready to take off") comes back as a single clause.
List<String> splitClauses(String text) {
  return text
      .split(_clauseBoundary)
      .map((c) => c.trim())
      .where((c) => c.isNotEmpty)
      .toList(growable: false);
}
