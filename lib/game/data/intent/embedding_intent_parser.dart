import 'dart:typed_data';

import '../../../core/ml/text_embedder.dart';
import '../../../domain/entities/voice_intent.dart';
import '../../../domain/repositories/intent_parser.dart';
import '../../domain/intent_catalog.dart';
import 'anchor_vector_cache.dart';

/// Semantic intent classification via cosine similarity against embedded
/// catalogue anchor phrases — the default `embedding` [IntentEngine]. Fits
/// the classification-only job `ExecuteVoiceCommand` actually needs (it only
/// reads `action` + `confidence`, never generates text). ~5-15ms CPU,
/// deterministic, no subprocess.
class EmbeddingIntentParser implements IntentParser {
  EmbeddingIntentParser._(this._embedder, this._rowVectors, this._rowActions);

  final TextEmbedder _embedder;
  final List<Float32List> _rowVectors;
  final List<String> _rowActions;

  /// Cosine similarity below this is not a match at all -> [VoiceIntent.none].
  /// Measured (tool/bench/intent_margin_probe.dart): real commands start at 0.60,
  /// talk that is not a command reaches 0.51. The calibration below still starts
  /// at 0.30, so a kept match reads 0.72 or more.
  static const _rejectBelowCosine = 0.55;

  /// Calibration curve mapping cosine similarity to a reported confidence,
  /// tuned so a clear match reads like a confident keyword hit and a
  /// borderline one reads like a shaky one.
  static const _calibrationMinCosine = 0.30;
  static const _calibrationMaxCosine = 0.80;
  static const _calibrationMinConfidence = 0.5;
  static const _calibrationMaxConfidence = 0.95;

  /// Embeds every [IntentSpec]'s `[label, ...keywords]` anchor phrases once
  /// up front (a warm-up step, like other engines do before their first real
  /// call), so `parse` is pure vector math. With a [cache], the vectors from an
  /// earlier launch are reused as long as the model and phrase list are
  /// unchanged — same vectors, so same classification, without re-running the
  /// model once per phrase at every start.
  static Future<EmbeddingIntentParser> create(
    TextEmbedder embedder, {
    List<IntentSpec> catalog = kIntentCatalog,
    AnchorVectorCache? cache,
  }) async {
    final texts = <String>[];
    final actions = <String>[];
    for (final spec in catalog) {
      for (final phrase in [spec.label, ...spec.keywords]) {
        if (phrase.trim().isEmpty) continue;
        texts.add(phrase);
        actions.add(spec.action);
      }
    }
    if (texts.isEmpty) {
      throw StateError('Intent catalog produced no anchor phrases to embed.');
    }
    var vectors = await cache?.load(texts);
    if (vectors == null) {
      vectors = await embedder.embedBatch(texts);
      await cache?.save(texts, vectors);
    }
    return EmbeddingIntentParser._(embedder, vectors, actions);
  }

  @override
  Future<VoiceIntent> parse(String transcript) async {
    if (transcript.trim().isEmpty) {
      return VoiceIntent.none.copyWith(sourceText: transcript);
    }

    final query = await _embedder.embed(transcript);

    var bestCosine = -1.0;
    var bestAction = '';
    for (var i = 0; i < _rowVectors.length; i++) {
      final cosine = _dot(query, _rowVectors[i]); // both are L2-normalized
      if (cosine > bestCosine) {
        bestCosine = cosine;
        bestAction = _rowActions[i];
      }
    }

    if (bestCosine < _rejectBelowCosine) {
      return VoiceIntent.none.copyWith(sourceText: transcript);
    }
    return VoiceIntent(
      action: bestAction,
      confidence: _calibrate(bestCosine),
      sourceText: transcript,
    );
  }

  double _calibrate(double cosine) {
    final t = ((cosine - _calibrationMinCosine) /
            (_calibrationMaxCosine - _calibrationMinCosine))
        .clamp(0.0, 1.0);
    return _calibrationMinConfidence +
        t * (_calibrationMaxConfidence - _calibrationMinConfidence);
  }

  static double _dot(Float32List a, Float32List b) {
    var sum = 0.0;
    for (var i = 0; i < a.length; i++) {
      sum += a[i] * b[i];
    }
    return sum;
  }

  Future<void> dispose() => _embedder.dispose();
}
