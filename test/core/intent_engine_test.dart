import 'package:ava/domain/intent_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromId: known ids, unknown/null/legacy → embedding', () {
    expect(IntentEngine.fromId('keyword'), IntentEngine.keyword);
    expect(IntentEngine.fromId('embedding'), IntentEngine.embedding);
    expect(IntentEngine.fromId('llama'), IntentEngine.llama);
    expect(IntentEngine.fromId('ollama'), IntentEngine.ollama);
    for (final legacy in [null, '', 'garbage', 'fast_path', 'qwen']) {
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

  test('model-id constants are non-empty and stable-looking', () {
    expect(kOllamaIntentModel, 'qwen2.5:1.5b');
    expect(kLlamaIntentModel, endsWith('.gguf'));
    expect(kEmbeddingModelRepo, contains('/'));
  });
}
