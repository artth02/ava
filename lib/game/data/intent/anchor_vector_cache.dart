import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../../core/logging/console_log.dart';
import '../../../core/ml/text_embedder.dart';

/// On-disk cache of the embedded catalogue anchor phrases.
///
/// Embedding every anchor is deterministic for a given model and phrase list, yet
/// it used to run — one ONNX inference per phrase, in sequence — on every launch
/// and gated the whole runtime boot. The vectors are stored exactly as the model
/// produced them, so a cache hit yields the same classifier, bit for bit.
///
/// A cache is only ever an optimisation: any read problem (missing, truncated,
/// stale, unreadable) is a miss, and a failed write is logged and ignored.
///
/// File layout (little-endian): `magic u32 · version u32 · dim u32 · count u32 ·
/// sha256(fingerprint + phrases) 32 bytes · count × dim × float32`.
class AnchorVectorCache {
  AnchorVectorCache({
    required this.file,
    required this.modelFingerprint,
    this.log,
  }) : assert(modelFingerprint != '', 'an empty fingerprint would never '
            'invalidate — do not build a cache without one');

  final File file;

  /// Identity of the model that produced the vectors (see
  /// [OnnxTextEmbedder.fingerprint]); a different model is a different cache.
  final String modelFingerprint;
  final ConsoleLog? log;

  static const _magic = 0x41564145; // "AVAE"
  static const _version = 1;
  static const _digestBytes = 32;
  static const _headerBytes = 16 + _digestBytes;
  static const _dim = TextEmbedder.dimensions;

  List<int> _digest(List<String> phrases) =>
      sha256.convert(utf8.encode('$modelFingerprint\n${phrases.join('\n')}')).bytes;

  /// The cached vectors for exactly [phrases], or null on any kind of miss.
  Future<List<Float32List>?> load(List<String> phrases) async {
    try {
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.length < _headerBytes) return _miss('file is truncated');

      final data = ByteData.sublistView(bytes);
      if (data.getUint32(0, Endian.little) != _magic ||
          data.getUint32(4, Endian.little) != _version) {
        return _miss('unknown format');
      }
      final dim = data.getUint32(8, Endian.little);
      final count = data.getUint32(12, Endian.little);
      if (dim != _dim ||
          count != phrases.length ||
          bytes.length != _headerBytes + count * dim * 4) {
        return _miss('shape differs');
      }
      final want = _digest(phrases);
      for (var i = 0; i < _digestBytes; i++) {
        if (bytes[16 + i] != want[i]) return _miss('model or catalogue changed');
      }

      final out = <Float32List>[];
      var offset = _headerBytes;
      for (var i = 0; i < count; i++) {
        final v = Float32List(dim);
        for (var d = 0; d < dim; d++, offset += 4) {
          v[d] = data.getFloat32(offset, Endian.little);
        }
        out.add(v);
      }
      return out;
    } catch (e) {
      log?.warning('Anchor embedding cache unreadable ($e) — recomputing');
      return null;
    }
  }

  /// Writes [vectors] (one per [phrases] entry) atomically. Never throws.
  Future<void> save(List<String> phrases, List<Float32List> vectors) async {
    try {
      if (vectors.length != phrases.length) {
        throw StateError('${vectors.length} vectors for ${phrases.length} phrases');
      }
      final out = Uint8List(_headerBytes + vectors.length * _dim * 4);
      final data = ByteData.sublistView(out)
        ..setUint32(0, _magic, Endian.little)
        ..setUint32(4, _version, Endian.little)
        ..setUint32(8, _dim, Endian.little)
        ..setUint32(12, vectors.length, Endian.little);
      out.setRange(16, 16 + _digestBytes, _digest(phrases));
      var offset = _headerBytes;
      for (final v in vectors) {
        if (v.length != _dim) throw StateError('vector of ${v.length} dims');
        for (var d = 0; d < _dim; d++, offset += 4) {
          data.setFloat32(offset, v[d], Endian.little);
        }
      }

      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(out, flush: true);
      await tmp.rename(file.path);
    } catch (e) {
      log?.warning('Could not write the anchor embedding cache ($e)');
    }
  }

  List<Float32List>? _miss(String why) {
    log?.info('Anchor embedding cache not used: $why');
    return null;
  }
}
