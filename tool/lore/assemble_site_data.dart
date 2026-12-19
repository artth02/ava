/// Writes the product site's `data/` folder from the published builds:
/// `index.json` and the compressed files it names (`site_index.dart`): the
/// game halves, and the online half as prices and articles. Also the single
/// `universe.sqlite` and `corpus.json` that A.V.A before 1.105 downloads.
///
///   dart run tool/lore/assemble_site_data.dart [--out site/data]
///
/// `.github/workflows/pages.yml` runs it on every deploy.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/db/universe_part.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_releases.dart';
import 'package:ava/game/data/lore/ingest/corpus_writer.dart';
import 'package:ava/game/data/lore/ingest/site_index.dart';
import 'package:crypto/crypto.dart';

import 'fetch_published.dart' show downloadSingleFile;
import 'github.dart';

Future<void> main(List<String> args) async {
  final out = option(args, '--out') ?? 'site/data';
  final github = GitHub();
  final tags = await github.releaseTags();
  final work = Directory.systemTemp.createTempSync('ava_site_');
  try {
    final served = <SiteEntry>[];
    for (final (part, channel) in [
      for (final c in kBuiltChannels) (UniversePart.game, c),
      (UniversePart.online, null),
    ]) {
      // The newest ones hold every format still served: publishing keeps those.
      final newest = [for (final r in releasesOf(tags, part, channel: channel)) await github.manifest(r)];
      for (final m in servedBuilds(newest)) {
        final name = part == UniversePart.game ? gameDbName(channel!) : kOnlineDbName;
        final dir = '${work.path}/${m.buildId}';
        await github.download(m.buildId, [name], dir);
        final built = File('$dir/$name');
        _expectBuild(built, m);
        if (part == UniversePart.game) {
          served.add(_serve(DataFile.game, built, m, out));
        } else {
          final prices = '$dir/prices.sqlite', articles = '$dir/articles.sqlite';
          splitOnlineHalf(built.path, prices: prices, articles: articles);
          served
            ..add(_serve(DataFile.online, File(prices), m, out))
            ..add(_serve(DataFile.articles, File(articles), m, out));
        }
      }
    }
    if (served.isNotEmpty) {
      File('$out/index.json').writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(siteIndex(served, generatedAt: DateTime.now())));
    }

    final single = '${work.path}/single';
    if (await downloadSingleFile(github, tags, single)) {
      Directory(out).createSync(recursive: true);
      for (final name in const [kSingleDbName, 'corpus.json']) {
        File('$single/$name').copySync('$out/$name');
      }
    } else {
      summary('No game data is published yet');
    }
  } finally {
    work.deleteSync(recursive: true);
  }
}

void _expectBuild(File database, CorpusBuildManifest m) {
  if (database.lengthSync() != m.bytes || '${sha256.convert(database.readAsBytesSync())}' != m.sha256) {
    throw StateError('${m.buildId}: the published file isn\'t the one its manifest describes');
  }
}

/// [database] compressed into [out].
SiteEntry _serve(DataFile kind, File database, CorpusBuildManifest m, String out) {
  final bytes = database.readAsBytesSync();
  final packed = GZipCodec(level: 9).encode(bytes);
  final hash = '${sha256.convert(packed)}';
  final path = siteFilePath(hash);
  File('$out/$path')
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(packed);
  summary('Serving the ${kind.name} file of **${m.buildId}**: ${bytes.length} bytes, ${packed.length} to download');
  return (
    kind: kind,
    build: m,
    file: (path: path, sha256: hash, bytes: packed.length),
    database: (sha256: '${sha256.convert(bytes)}', bytes: bytes.length),
  );
}
