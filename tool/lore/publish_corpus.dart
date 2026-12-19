/// Publishes the halves just built and checked in a build folder, each as a
/// GitHub Release named by its build id, then deletes builds past the last
/// ten of each part and channel (`corpus_releases.dart`).
///
///   dart run tool/lore/publish_corpus.dart --part game|online|both [--channel live] [--dir build/corpus] [--allow-older true]
///
/// A game half older than the published one isn't published, unless
/// `--allow-older true`. An online half that says the same as the last one isn't
/// published. Starts the workflows that follow: the site, and after a LIVE game
/// half the prices matched to it.
library;

import 'dart:io';

import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/db/universe_part.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_releases.dart';
import 'package:ava/game/data/lore/ingest/corpus_writer.dart';

import 'github.dart';

Future<void> main(List<String> args) async {
  final dir = option(args, '--dir') ?? 'build/corpus';
  final channel = option(args, '--channel') ?? kDefaultChannel;
  final built = option(args, '--part');
  final parts = switch (built) {
    'game' => const [UniversePart.game],
    'online' => const [UniversePart.online],
    'both' => UniversePart.values,
    _ => throw ArgumentError.value(built, '--part', 'game, online or both'),
  };
  if (!File('$dir/report.md').readAsStringSync().startsWith('# Corpus build: PASSED')) {
    throw StateError('$dir/report.md doesn\'t say this build passed: nothing published');
  }

  final github = GitHub();
  if (parts.contains(UniversePart.game) && option(args, '--allow-older') != 'true') {
    final manifest = CorpusBuildManifest.parse(
        File(PartFiles(dir, UniversePart.game, channel: channel).manifest).readAsStringSync());
    refuseOlderGame(await github.releaseTags(), channel: channel, gameVersion: manifest.gameVersion);
  }
  var published = false;
  for (final part in parts) {
    final files = PartFiles(dir, part, channel: channel);
    final manifest = CorpusBuildManifest.parse(File(files.manifest).readAsStringSync());
    if (part == UniversePart.online &&
        File(files.previousDatabase).existsSync() &&
        sameOnlineData(files.database, files.previousDatabase)) {
      summary('Prices and mining spots are the same as last time: nothing published');
      continue;
    }
    await github.publish(
      manifest.buildId,
      title: part == UniversePart.game
          ? 'Game data $channel ${manifest.gameVersion}'
          : 'Prices and mining spots ${manifest.dbBuiltAt.toIso8601String().substring(0, 10)}',
      notesFile: '$dir/report.md',
      files: [
        files.database,
        files.manifest,
        '$dir/report.md',
        if (part == UniversePart.game) ...[
          '$dir/online-seed.json',
          '$dir/sim.json',
          '$dir/last-good/ids-$channel.json',
        ],
      ],
    );
    published = true;
    summary('Published **${manifest.buildId}**');
  }
  if (!published) return;

  await github.startWorkflow('pages.yml');
  if (built == 'game' && channel == kDefaultChannel) await github.startWorkflow('corpus-online.yml');

  final tags = await github.releaseTags();
  for (final part in parts) {
    final releases = releasesOf(tags, part, channel: part == UniversePart.game ? channel : null);
    if (releases.length <= kReleasesKept) continue;
    for (final tag in releasesToDelete([for (final r in releases) await github.manifest(r)])) {
      await github.deleteRelease(tag);
      summary('Deleted the old build $tag');
    }
  }
}
