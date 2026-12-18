import 'dart:typed_data';

import 'package:ava/core/ml/fake_text_embedder.dart';
import 'package:ava/game/data/intent/embedding_intent_parser.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

Float32List _axis(int index, int dim) =>
    Float32List.fromList(List.generate(dim, (i) => i == index ? 1.0 : 0.0));

// Two orthonormal "meanings" and a near-duplicate of the first, so cosine
// similarity is exactly controllable regardless of the real catalog's size.
const _catalog = [
  IntentSpec(
    action: 'toggle_landing_gear',
    category: 'flight',
    bindingIds: ['v_toggle_landing_system'],
    label: 'landing gear',
    keywords: ['gear'],
    replies: ['Cycling the landing gear.'],
  ),
  IntentSpec(
    action: 'toggle_shields',
    category: 'combat',
    bindingIds: ['v_toggle_shields'],
    label: 'shields',
    keywords: ['shields'],
    replies: ['Switching shield power.'],
  ),
];

void main() {
  late FakeTextEmbedder embedder;

  setUp(() {
    const dim = 384;
    embedder = FakeTextEmbedder(overrides: {
      'landing gear': _axis(0, dim),
      'gear': _axis(0, dim),
      'shields': _axis(1, dim),
      // 0.9 along axis 0, sqrt(1-0.81) along a third axis -> cosine 0.9 vs
      // the gear anchors, ~0 vs the shields anchor.
      'gear up please': Float32List.fromList(
          List.generate(dim, (i) => i == 0 ? 0.9 : (i == 2 ? 0.43589 : 0.0))),
      // Pure noise direction: ~0 cosine against every anchor.
      'completely unrelated mumbling': _axis(10, dim),
    });
  });

  test('a near-duplicate phrase resolves to the matching action', () async {
    final parser = await EmbeddingIntentParser.create(embedder,
        catalog: _catalog);
    final intent = await parser.parse('gear up please');

    expect(intent.action, 'toggle_landing_gear');
    expect(intent.confidence, greaterThan(0.8));
  });

  test('picks the closer of two candidate meanings', () async {
    final parser = await EmbeddingIntentParser.create(embedder,
        catalog: _catalog);
    final intent = await parser.parse('shields');

    expect(intent.action, 'toggle_shields');
    expect(intent.confidence, greaterThan(0.9));
  });

  test('below the cosine floor returns VoiceIntent.none', () async {
    final parser = await EmbeddingIntentParser.create(embedder,
        catalog: _catalog);
    final intent = await parser.parse('completely unrelated mumbling');

    expect(intent.isActionable, isFalse);
    expect(intent.sourceText, 'completely unrelated mumbling');
  });

  test('empty transcript short-circuits to VoiceIntent.none', () async {
    final parser = await EmbeddingIntentParser.create(embedder,
        catalog: _catalog);
    final intent = await parser.parse('   ');

    expect(intent.isActionable, isFalse);
  });
}
