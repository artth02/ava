/// `index.json` on the product site, read and checked: what there is to
/// download (`ingest/site_index.dart` writes it). Anything malformed throws,
/// so a half-deployed or foreign page is never taken for data.
library;

import 'dart:convert';

import '../../db/installed_data.dart';
import '../ingest/site_index.dart' show kSiteIndexFormat;

/// One published file.
class PublishedFile {
  PublishedFile({
    required this.kind,
    required this.channel,
    required this.schema,
    required this.builtAt,
    required this.gameVersion,
    required this.path,
    required this.sha256,
    required this.bytes,
    required this.databaseSha256,
    required this.databaseBytes,
    this.added = const {},
  }) {
    if ((kind == DataFile.game) != (channel != null)) {
      throw FormatException('a game file has a channel, the others none', '$kind $channel');
    }
    for (final hash in [sha256, databaseSha256]) {
      if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) throw FormatException('not a SHA-256', hash);
    }
    if (schema < 1 || bytes < 1 || databaseBytes < 1) throw const FormatException('a size or schema below 1');
    if (bytes > kMaxDownload || databaseBytes > kMaxDatabase) {
      throw FormatException('too big to be game data', '$bytes / $databaseBytes bytes');
    }
    // Only ever a file under the index's own address.
    if (!RegExp(r'^files/[0-9a-f]{64}\.sqlite\.gz$').hasMatch(path)) throw FormatException('unexpected path', path);
  }

  factory PublishedFile.fromJson(DataFile kind, Map<String, dynamic> json) {
    final file = json['file'] as Map<String, dynamic>;
    final database = json['database'] as Map<String, dynamic>;
    return PublishedFile(
      kind: kind,
      channel: json['channel'] as String?,
      schema: json['schema'] as int,
      builtAt: DateTime.parse(json['builtAt'] as String).toUtc(),
      gameVersion: json['gameVersion'] as String,
      path: file['path'] as String,
      sha256: file['sha256'] as String,
      bytes: file['bytes'] as int,
      databaseSha256: database['sha256'] as String,
      databaseBytes: database['bytes'] as int,
      added: {
        for (final MapEntry(:key, :value) in (json['changelog'] as Map<String, dynamic>? ?? const {}).entries)
          if (value is Map && value['added'] is int) key: value['added'] as int,
      },
    );
  }

  final DataFile kind;

  /// A game file's; null for the files every channel shares.
  final String? channel;

  /// The database format: an app opens its own only.
  final int schema;

  /// When this data was built (the articles: when they were fetched). Later
  /// is newer.
  final DateTime builtAt;
  final String gameVersion;

  /// The compressed file, relative to the index.
  final String path;
  final String sha256;
  final int bytes;

  /// The database inside.
  final String databaseSha256;
  final int databaseBytes;

  /// A game file: how many the version added, by the wiki's words ("vehicle",
  /// "item", "blueprint").
  final Map<String, int> added;
}

/// Far over today's 14 and 57 MB; a runaway download stops here.
const int kMaxDownload = 200 * 1000 * 1000;
const int kMaxDatabase = 600 * 1000 * 1000;

class CorpusIndex {
  const CorpusIndex(this.files);

  factory CorpusIndex.parse(String body) {
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      if (json['format'] != kSiteIndexFormat) throw FormatException('index format ${json['format']}');
      return CorpusIndex({
        for (final kind in DataFile.values)
          // The articles list is newer than the format: none says nothing.
          kind: [
            for (final e in json[kind.name] as List? ?? const [])
              PublishedFile.fromJson(kind, e as Map<String, dynamic>),
          ],
      });
    } on TypeError catch (e) {
      throw FormatException('the index isn\'t the shape it should be ($e)');
    }
  }

  /// Newest format first within a kind and channel.
  final Map<DataFile, List<PublishedFile>> files;
}
