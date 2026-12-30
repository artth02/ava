import 'package:ava/game/domain/lore/retrieval_metrics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const found = ['Arrow', 'Gladius', 'Hornet', 'Aurora'];

  test('recall is the share of what was needed that turned up within k', () {
    expect(recallAt(found, {'Gladius', 'Aurora'}), 1);
    expect(recallAt(found, {'Gladius', 'Aurora'}, k: 2), 0.5);
    expect(recallAt(found, {'Zorg'}), 0);
    expect(recallAt(const [], {'Gladius'}), 0);
  });

  test('precision is the share of the top k that is relevant', () {
    expect(precisionAt(found, {'Arrow', 'Gladius'}, k: 2), 1);
    expect(precisionAt(found, {'Arrow', 'Gladius'}), 0.5);
    expect(precisionAt(const [], {'Arrow'}), 0);
  });

  test('reciprocal rank is 1 over the first relevant position', () {
    expect(reciprocalRank(found, {'Arrow'}), 1);
    expect(reciprocalRank(found, {'Hornet', 'Aurora'}), closeTo(1 / 3, 1e-9));
    expect(reciprocalRank(found, {'Zorg'}), 0);
  });

  test('nothing relevant to find, or a k below 1, is a mistake in the corpus', () {
    expect(() => recallAt(found, {}), throwsArgumentError);
    expect(() => precisionAt(found, {'Arrow'}, k: 0), throwsArgumentError);
  });

  test('a report averages its questions and names the incomplete ones', () {
    final report = RetrievalReport([
      RetrievalCase('How big is the Gladius?', ['Gladius'], {'Gladius'}),
      RetrievalCase('Gladius or Arrow?', ['Gladius'], {'Gladius', 'Arrow'}),
    ]);
    expect(report.meanRecall, 0.75);
    expect(report.mrr, 1);
    expect(report.misses.map((c) => c.ask), ['Gladius or Arrow?']);
    expect(report.toString(), contains('recall@5 0.750'));
  });
}
