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

import '../../db/universe_part.dart';

/// A game version as the API reports it: "4.10.1-LIVE.12660092". The part
/// before the first "-" is the patch ("4.10.1").
final _gameVersion = RegExp(r'^\d+\.\d+(?:\.\d+)?(?:-[A-Za-z]+(?:\.\d+)?)?$');

/// Whether [version] came out before [than]: by patch, then by build number.
/// Two builds of one patch are only told apart when both name their number.
bool isOlderGameVersion(String version, String than) {
  List<int> numbers(String v) {
    if (!_gameVersion.hasMatch(v)) throw FormatException('not a game version', v);
    final [patch, ...build] = v.split('-');
    final parts = [for (final n in patch.split('.')) int.parse(n)];
    return [...parts, if (parts.length < 3) 0, ?int.tryParse(build.join().split('.').last)];
  }

  final a = numbers(version), b = numbers(than);
  for (var i = 0; i < a.length && i < b.length; i++) {
    if (a[i] != b[i]) return a[i] < b[i];
  }
  return false;
}

/// Throws unless every one of [records] (the [what] page's rows) says it is
/// from [gameVersion]: a page that ignored the version it was asked for would
/// quietly mix two game versions in one build.
void expectGameVersion(String gameVersion, Iterable<Map<String, dynamic>> records, String what) {
  for (final r in records) {
    if (r['version'] == gameVersion) continue;
    throw StateError('asked for $gameVersion, but $what "${r['name'] ?? r['title'] ?? r['uuid']}" '
        'is from "${r['version']}"');
  }
}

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
    this.part,
    this.channel,
    this.sourceRevision,
    this.changelog,
    this.textsAt,
    this.pricesAt,
  }) {
    if ((part == UniversePart.game) != (channel != null)) {
      throw ArgumentError.value(channel, 'channel', 'a game half has one, anything else none');
    }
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

  /// Which half this is; null for the single file holding both.
  final UniversePart? part;

  /// A game half's channel ("live", "ptu").
  final String? channel;

  /// The extract commit a game half was built from: a version's data is
  /// corrected after it first appears.
  final String? sourceRevision;

  /// What the game version added, removed and changed, per kind, as the API
  /// counts it.
  final Map<String, dynamic>? changelog;

  /// An online half: when its articles were fetched (they carry over between
  /// price builds), and how new the newest price in it is.
  final DateTime? textsAt;
  final DateTime? pricesAt;

  /// The game's own build number (13165946 of "4.10.3-LIVE.13165946"), the
  /// same one the launcher writes in `build_manifest.id`.
  int? get p4Change => int.tryParse(gameVersion.split('.').last);

  /// "game-live-4.10.3-LIVE.13165946-20261218-0623", "online-20261218-0631".
  String get buildId {
    String two(int n) => '$n'.padLeft(2, '0');
    final t = dbBuiltAt.toUtc();
    final stamp = '${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}';
    return switch (part) {
      UniversePart.game => 'game-$channel-$gameVersion-$stamp',
      UniversePart.online => 'online-$stamp',
      null => 'corpus-$gameVersion-$stamp',
    };
  }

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
        if (part != null) ...{'part': part!.name, 'buildId': buildId},
        if (channel != null) ...{'channel': channel, 'p4Change': p4Change},
        'sourceRevision': ?sourceRevision,
        'changelog': ?changelog,
        'textsAt': ?textsAt?.toUtc().toIso8601String(),
        'pricesAt': ?pricesAt?.toUtc().toIso8601String(),
      };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// The same build with [counts] in place of its own.
  CorpusBuildManifest withCounts(Map<String, int> counts) => CorpusBuildManifest(
        corpusVersion: corpusVersion,
        schemaVersion: schemaVersion,
        gameVersion: gameVersion,
        sourceBuiltAt: sourceBuiltAt,
        dbBuiltAt: dbBuiltAt,
        embeddingModel: embeddingModel,
        counts: counts,
        bytes: bytes,
        sha256: sha256,
        chunksEmbedded: chunksEmbedded,
        chunksReused: chunksReused,
        part: part,
        channel: channel,
        sourceRevision: sourceRevision,
        changelog: changelog,
        textsAt: textsAt,
        pricesAt: pricesAt,
      );

  static CorpusBuildManifest parse(String text) => switch (jsonDecode(text)) {
        final Map<String, dynamic> json => CorpusBuildManifest.fromJson(json),
        _ => throw const FormatException('corpus.json: not an object'),
      };

  /// Throws [FormatException] for a file that isn't a manifest this code
  /// wrote.
  factory CorpusBuildManifest.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) => json[key] == null ? null : DateTime.parse(json[key] as String);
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
        part: switch (field<String?>('part')) {
          null => null,
          final name => UniversePart.values.asNameMap()[name] ??
              (throw FormatException('corpus.json: no such part "$name"')),
        },
        channel: field<String?>('channel'),
        sourceRevision: field<String?>('sourceRevision'),
        changelog: field<Map<String, dynamic>?>('changelog'),
        textsAt: date('textsAt'),
        pricesAt: date('pricesAt'),
      );
    } on ArgumentError catch (e) {
      throw FormatException('corpus.json: ${e.message}');
    }
  }
}
