import 'package:ava/domain/intent_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromId: known ids, unknown/null/legacy → embedding', () {
    expect(IntentEngine.fromId('keyword'), IntentEngine.keyword);
    expect(IntentEngine.fromId('embedding'), IntentEngine.embedding);
    // 'llama' is a removed legacy value (IntentEngine.llama no longer
    // exists) — a pref file from an older build must still open cleanly.
    for (final legacy in [null, '', 'garbage', 'fast_path', 'qwen', 'llama']) {
      expect(IntentEngine.fromId(legacy), IntentEngine.embedding, reason: '$legacy');
    }
  });

  test('id round-trips through fromId', () {
    for (final e in IntentEngine.values) {
      expect(IntentEngine.fromId(e.id), e);
    }
  });

  test('only keyword is self-contained', () {
    expect(IntentEngine.keyword.isSelfContained, isTrue);
    for (final e in IntentEngine.values.where((e) => e != IntentEngine.keyword)) {
      expect(e.isSelfContained, isFalse, reason: e.name);
    }
  });

  test('fallback is embedding', () {
    expect(IntentEngine.fallback, IntentEngine.embedding);
  });

  test('embedding model repo constant is stable-looking', () {
    expect(kEmbeddingModelRepo, contains('/'));
  });
}
