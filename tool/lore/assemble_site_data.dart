/// Writes the product site's `data/` folder from the published builds:
/// `index.json` and the compressed files it names (`site_index.dart`), plus
/// the single `universe.sqlite` and `corpus.json` today's app downloads.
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
import 'package:ava/game/data/lore/ingest/site_index.dart';
import 'package:crypto/crypto.dart';

import 'fetch_published.dart' show downloadForApp;
import 'github.dart';

Future<void> main(List<String> args) async {
  final out = option(args, '--out') ?? 'site/data';
  final github = GitHub();
  final tags = await github.releaseTags();
  final work = Directory.systemTemp.createTempSync('ava_site_');
  try {
    final served = <(CorpusBuildManifest, SiteFile)>[];
    for (final (part, channel) in [
      for (final c in kBuiltChannels) (UniversePart.game, c),
      (UniversePart.online, null),
    ]) {
      // The newest ones hold every format still served: publishing keeps those.
      final newest = [for (final r in releasesOf(tags, part, channel: channel)) await github.manifest(r)];
      for (final m in servedBuilds(newest)) {
        final name = part == UniversePart.game ? gameDbName(channel!) : kOnlineDbName;
        await github.download(m.buildId, [name], '${work.path}/${m.buildId}');
        served.add((m, _compress(File('${work.path}/${m.buildId}/$name'), m, out)));
        summary('Serving **${m.buildId}**: ${m.bytes} bytes, ${served.last.$2.bytes} to download');
      }
    }
    if (served.isNotEmpty) {
      File('$out/index.json').writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(siteIndex(served, generatedAt: DateTime.now())));
    }

    final single = '${work.path}/single';
    if (await downloadForApp(github, tags, single)) {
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

/// [database] compressed into [out], after checking it is what [m] says.
SiteFile _compress(File database, CorpusBuildManifest m, String out) {
  final bytes = database.readAsBytesSync();
  if (bytes.length != m.bytes || '${sha256.convert(bytes)}' != m.sha256) {
    throw StateError('${m.buildId}: the published file isn\'t the one its manifest describes');
  }
  final packed = GZipCodec(level: 9).encode(bytes);
  final hash = '${sha256.convert(packed)}';
  final path = siteFilePath(hash);
  File('$out/$path')
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(packed);
  return (path: path, sha256: hash, bytes: packed.length);
}
