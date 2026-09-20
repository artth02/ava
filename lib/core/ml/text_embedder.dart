import 'dart:async' show unawaited;
import 'dart:io';
import 'dart:math' show sqrt;
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:path/path.dart' as p;

import 'wordpiece_tokenizer.dart';

/// 384-dim sentence embeddings. Shared by intent classification (now) and lore
/// RAG retrieval (later — `LoreChunk.@HnswIndex(dimensions: 384)` is already
/// committed against this exact width).
abstract interface class TextEmbedder {
  static const dimensions = 384;

  Future<Float32List> embed(String text);
  Future<List<Float32List>> embedBatch(List<String> texts);
  Future<void> dispose();
}

/// `all-MiniLM-L6-v2` (or any `bert-base-uncased`-vocab, 384-dim sentence
/// encoder) via `flutter_onnxruntime`. Expects the standard Xenova/HF ONNX
/// export: inputs `input_ids`/`attention_mask`/`token_type_ids` (int64),
/// output `last_hidden_state` (float32, [1, seqLen, 384]) — mean-pooled over
/// the attention mask and L2-normalized here, since that export ships
/// token-level embeddings, not a pre-pooled sentence vector.
class OnnxTextEmbedder implements TextEmbedder {
  OnnxTextEmbedder._(this._session, this._tokenizer);

  final OrtSession _session;
  final WordPieceTokenizer _tokenizer;

  static const _modelFile = 'model_quantized.onnx';
  static const _vocabFile = 'vocab.txt';

  /// Directory expected to hold `model_quantized.onnx` + `vocab.txt`.
  static String modelDir(String appSupportPath) =>
      p.join(appSupportPath, 'embedding');

  /// Identity of the installed model files (size + modification time of the
  /// weights and vocabulary) — anything derived from the model's output, such as
  /// cached embeddings, is only valid while this is unchanged. Empty when the
  /// model is not installed.
  static String fingerprint(String appSupportPath) {
    final dir = modelDir(appSupportPath);
    final parts = <String>[];
    for (final name in const [_modelFile, _vocabFile]) {
      final f = File(p.join(dir, name));
      if (!f.existsSync()) return '';
      final stat = f.statSync();
      parts.add('$name:${stat.size}:${stat.modified.millisecondsSinceEpoch}');
    }
    return parts.join('|');
  }

  static bool isInstalled(String appSupportPath) {
    final dir = modelDir(appSupportPath);
    return File(p.join(dir, _modelFile)).existsSync() &&
        File(p.join(dir, _vocabFile)).existsSync();
  }

  static Future<OnnxTextEmbedder> load(String appSupportPath) async {
    final dir = modelDir(appSupportPath);
    final tokenizer =
        await WordPieceTokenizer.loadFromFile(p.join(dir, _vocabFile));
    final session =
        await OnnxRuntime().createSession(p.join(dir, _modelFile));
    _requireIo(session, 'input_ids');
    _requireIo(session, 'attention_mask');
    _requireIo(session, 'token_type_ids');
    if (!session.outputNames.contains('last_hidden_state')) {
      throw StateError(
        'Embedding model has no "last_hidden_state" output '
        '(got ${session.outputNames}) — expected a Xenova-style export.',
      );
    }
    return OnnxTextEmbedder._(session, tokenizer);
  }

  static void _requireIo(OrtSession session, String inputName) {
    if (!session.inputNames.contains(inputName)) {
      throw StateError(
        'Embedding model is missing input "$inputName" '
        '(got ${session.inputNames}) — expected a Xenova-style export.',
      );
    }
  }

  @override
  Future<Float32List> embed(String text) async {
    final encoded = _tokenizer.encode(text);
    final seqLen = encoded.length;

    final inputIds = await OrtValue.fromList(
        Int64List.fromList(encoded.inputIds), [1, seqLen]);
    final attentionMask = await OrtValue.fromList(
        Int64List.fromList(encoded.attentionMask), [1, seqLen]);
    final tokenTypeIds = await OrtValue.fromList(
        Int64List.fromList(encoded.tokenTypeIds), [1, seqLen]);

    try {
      final outputs = await _session.run({
        'input_ids': inputIds,
        'attention_mask': attentionMask,
        'token_type_ids': tokenTypeIds,
      });
      try {
        final hidden = await outputs['last_hidden_state']!.asFlattenedList();
        return meanPoolAndNormalize(
          hidden.map((e) => (e as num).toDouble()).toList(growable: false),
          seqLen,
          encoded.attentionMask,
        );
      } finally {
        for (final v in outputs.values) {
          unawaited(v.dispose());
        }
      }
    } finally {
      unawaited(inputIds.dispose());
      unawaited(attentionMask.dispose());
      unawaited(tokenTypeIds.dispose());
    }
  }

  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async {
    // No shared padding/batching yet — fine for occasional lore-ingest calls,
    // not on the per-utterance intent path.
    final out = <Float32List>[];
    for (final t in texts) {
      out.add(await embed(t));
    }
    return out;
  }

  @override
  Future<void> dispose() => _session.close();
}

/// Mean-pools [flatHidden] (a flattened `[seqLen, dim]` tensor) over the
/// positions where [attentionMask] is 1, then L2-normalizes. Pure function —
/// no ONNX Runtime needed — so it's directly unit-testable.
Float32List meanPoolAndNormalize(
  List<double> flatHidden,
  int seqLen,
  List<int> attentionMask, {
  int dim = TextEmbedder.dimensions,
}) {
  if (flatHidden.length != seqLen * dim) {
    throw StateError(
      'Embedding output has ${flatHidden.length} values for seqLen=$seqLen '
      '— expected ${seqLen * dim} (dim=$dim). Model is not a $dim-dim encoder.',
    );
  }

  final pooled = Float64List(dim);
  var maskSum = 0;
  for (var t = 0; t < seqLen; t++) {
    if (attentionMask[t] == 0) continue;
    maskSum++;
    final base = t * dim;
    for (var d = 0; d < dim; d++) {
      pooled[d] += flatHidden[base + d];
    }
  }
  if (maskSum == 0) {
    throw StateError('Attention mask is all-zero — nothing to pool.');
  }
  for (var d = 0; d < dim; d++) {
    pooled[d] /= maskSum;
  }

  var sumSq = 0.0;
  for (var d = 0; d < dim; d++) {
    sumSq += pooled[d] * pooled[d];
  }
  final norm = sumSq > 0 ? sqrt(sumSq) : 1.0;

  final result = Float32List(dim);
  for (var d = 0; d < dim; d++) {
    result[d] = pooled[d] / norm;
  }
  return result;
}
