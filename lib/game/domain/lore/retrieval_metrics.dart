/// Retrieval quality, apart from how an answer is worded: did the lookup find
/// what the question is about, and how near the top. Pure; the corpus test and
/// the eval tools feed it names and chunk titles.
///
/// A question's `relevant` set is what a correct lookup must surface; `found`
/// is what it returned, best first.
library;

/// Share of [relevant] that [found] holds within its first [k] entries (null
/// [k]: all). An empty [relevant] is an error: nothing could be missed.
double recallAt(List<String> found, Set<String> relevant, {int? k}) {
  if (relevant.isEmpty) throw ArgumentError.value(relevant, 'relevant', 'must not be empty');
  final top = _top(found, k).toSet();
  return relevant.where(top.contains).length / relevant.length;
}

/// Share of the first [k] entries of [found] that are relevant. Nothing found
/// is 0, since nothing found cannot be right.
double precisionAt(List<String> found, Set<String> relevant, {int? k}) {
  final top = _top(found, k);
  if (top.isEmpty) return 0;
  return top.where(relevant.contains).length / top.length;
}

/// 1 / rank of the first relevant entry (1 = first), 0 when none is found.
double reciprocalRank(List<String> found, Set<String> relevant) {
  for (final (i, name) in found.indexed) {
    if (relevant.contains(name)) return 1 / (i + 1);
  }
  return 0;
}

List<String> _top(List<String> found, int? k) {
  if (k != null && k < 1) throw ArgumentError.value(k, 'k', 'must be at least 1');
  return k == null || k >= found.length ? found : found.sublist(0, k);
}

/// One question's lookup, scored.
class RetrievalCase {
  RetrievalCase(this.ask, List<String> found, Set<String> relevant, {int k = 5})
      : found = List.unmodifiable(found),
        relevant = Set.unmodifiable(relevant),
        recall = recallAt(found, relevant, k: k),
        precision = precisionAt(found, relevant, k: k),
        rr = reciprocalRank(found, relevant);

  final String ask;
  final List<String> found;
  final Set<String> relevant;
  final double recall;
  final double precision;
  final double rr;

  /// Everything that was needed turned up.
  bool get complete => recall == 1;
}

/// A set of scored questions: the figures to hold steady from one change to
/// the next.
class RetrievalReport {
  RetrievalReport(Iterable<RetrievalCase> cases, {this.k = 5}) : cases = List.unmodifiable(cases);

  final List<RetrievalCase> cases;
  final int k;

  double _mean(double Function(RetrievalCase c) of) =>
      cases.isEmpty ? 0 : cases.map(of).reduce((a, b) => a + b) / cases.length;

  double get meanRecall => _mean((c) => c.recall);
  double get meanPrecision => _mean((c) => c.precision);

  /// Mean reciprocal rank over the questions.
  double get mrr => _mean((c) => c.rr);

  /// The questions that did not find everything.
  List<RetrievalCase> get misses => [for (final c in cases) if (!c.complete) c];

  @override
  String toString() => '${cases.length} questions: recall@$k ${meanRecall.toStringAsFixed(3)}, '
      'precision@$k ${meanPrecision.toStringAsFixed(3)}, MRR ${mrr.toStringAsFixed(3)}, '
      '${misses.length} incomplete';
}
