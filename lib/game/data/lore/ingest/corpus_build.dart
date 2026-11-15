/// What one corpus build is: the game version it holds, how big it is, and a
/// hash of the file, written as `corpus.json` next to `universe.sqlite` by
/// stage 2 (`tool/lore/build_universe_db.dart`). The refresh script, the
/// release script and (later) the app's "Check for updates" read it, so no one
/// has to remember what's in a file (`docs/corpus-refresh-plan.md`).
///
/// Pure Dart: stage 1 (`dart run`) and stage 2 both use it.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

/// A game version as the API reports it: "4.10.1-LIVE.12660092". The part
/// before the first "-" is the patch ("4.10.1").
final _gameVersion = RegExp(r'^\d+\.\d+(?:\.\d+)?(?:-[A-Za-z]+(?:\.\d+)?)?$');

/// The game build most of [records] name in their `version` field, or null
/// when none names one. The API tags every vehicle and item with the build
/// its data came from; a refresh straddling a deploy can see two, and the
/// majority is the one the corpus holds.
String? gameVersionOf(Iterable<Map<String, dynamic>> records) {
  final counts = <String, int>{};
  for (final r in records) {
    final v = r['version'];
    if (v is String && _gameVersion.hasMatch(v)) counts[v] = (counts[v] ?? 0) + 1;
  }
  if (counts.isEmpty) return null;
  return (counts.entries.toList()
        ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key)))
      .first
      .key;
}

/// The key an embedding is stored and reused under: a hash of exactly the
/// text that was embedded. A chunk whose text didn't change keeps its
/// vector from the last build instead of being embedded again.
String embeddingKey(String title, String body) =>
    sha256.convert(utf8.encode('$title\n\n$body')).toString();

/// `corpus.json`: one build's identity and size.
class CorpusBuildManifest {
  CorpusBuildManifest({
    required this.corpusVersion,
    required this.schemaVersion,
    required this.gameVersion,
    required this.sourceBuiltAt,
    required this.dbBuiltAt,
    required this.embeddingModel,
    required this.counts,
    required this.bytes,
    required this.sha256,
    required this.chunksEmbedded,
    required this.chunksReused,
  }) {
    if (corpusVersion < 1 || schemaVersion < 1) {
      throw ArgumentError('corpus and schema versions start at 1');
    }
    if (!_gameVersion.hasMatch(gameVersion)) {
      throw ArgumentError.value(gameVersion, 'gameVersion', 'not a game version');
    }
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256)) {
      throw ArgumentError.value(sha256, 'sha256', 'not a SHA-256 hex digest');
    }
    if (bytes <= 0) throw ArgumentError.value(bytes, 'bytes', 'an empty file');
    if (counts.values.any((n) => n < 0)) throw ArgumentError('negative row count');
    if (chunksEmbedded < 0 || chunksReused < 0) throw ArgumentError('negative chunk count');
  }

  /// `kCorpusVersion`: the shape stage 1 wrote.
  final int corpusVersion;

  /// `UniverseDatabase.kSchemaVersion`: what an app must read to open it.
  final int schemaVersion;

  /// What the API reported ("4.10.1-LIVE.12660092").
  final String gameVersion;

  /// When stage 1 fetched the sources, and when stage 2 wrote the file (UTC).
  final DateTime sourceBuiltAt;
  final DateTime dbBuiltAt;

  /// A hash of the embedding model's files: embeddings from another model
  /// are never reused.
  final String embeddingModel;

  /// Rows per table.
  final Map<String, int> counts;

  /// The file's size and SHA-256, for a download to check.
  final int bytes;
  final String sha256;

  /// Chunks embedded this build, and kept from the last one.
  final int chunksEmbedded;
  final int chunksReused;

  /// "4.10.1" of "4.10.1-LIVE.12660092".
  String get patch => gameVersion.split('-').first;

  Map<String, dynamic> toJson() => {
        'corpusVersion': corpusVersion,
        'schemaVersion': schemaVersion,
        'gameVersion': gameVersion,
        'sourceBuiltAt': sourceBuiltAt.toUtc().toIso8601String(),
        'dbBuiltAt': dbBuiltAt.toUtc().toIso8601String(),
        'embeddingModel': embeddingModel,
        'counts': Map.fromEntries(counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key))),
        'bytes': bytes,
        'sha256': sha256,
        'chunksEmbedded': chunksEmbedded,
        'chunksReused': chunksReused,
      };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Throws [FormatException] for a file that isn't a manifest this code
  /// wrote.
  factory CorpusBuildManifest.fromJson(Map<String, dynamic> json) {
    T field<T>(String key) {
      final v = json[key];
      if (v is! T) throw FormatException('corpus.json: "$key" missing or not a $T');
      return v;
    }

    try {
      return CorpusBuildManifest(
        corpusVersion: field<int>('corpusVersion'),
        schemaVersion: field<int>('schemaVersion'),
        gameVersion: field<String>('gameVersion'),
        sourceBuiltAt: DateTime.parse(field<String>('sourceBuiltAt')),
        dbBuiltAt: DateTime.parse(field<String>('dbBuiltAt')),
        embeddingModel: field<String>('embeddingModel'),
        counts: field<Map<String, dynamic>>('counts')
            .map((k, v) => MapEntry(k, v is int ? v : throw FormatException('corpus.json: count "$k"'))),
        bytes: field<int>('bytes'),
        sha256: field<String>('sha256'),
        chunksEmbedded: field<int>('chunksEmbedded'),
        chunksReused: field<int>('chunksReused'),
      );
    } on ArgumentError catch (e) {
      throw FormatException('corpus.json: ${e.message}');
    }
  }
}
