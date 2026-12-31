/// Downloads published builds into a build folder, ready to build on.
///
///   dart run tool/lore/fetch_published.dart --for game [--channel live] [--dir build/corpus] [--game-version v] [--allow-older true]
///       the last build of that channel (embeddings to reuse, and what the gate
///       compares with) and the online half the questions need. Before any
///       half was published: the last single-file build instead. Stops when the
///       version asked for is older than the published one (publish_corpus.dart
///       would refuse it, after asking the wiki for all of it).
///   dart run tool/lore/fetch_published.dart --for online
///       the LIVE game half and its seed, and the last online half.
///   dart run tool/lore/fetch_published.dart --for app
///       both halves, what the installer bundles.
///
/// For a game build it also says which part to build (`part=`, a step output):
/// `both` while there is no online half to check it with.
library;

import 'dart:io';

import 'package:ava/game/data/db/universe_db_locator.dart';
import 'package:ava/game/data/db/universe_part.dart';
import 'package:ava/game/data/lore/ingest/corpus_releases.dart';
import 'package:ava/game/data/lore/ingest/corpus_writer.dart';

import 'github.dart';

Future<void> main(List<String> args) async {
  final dir = option(args, '--dir') ?? 'build/corpus';
  final channel = option(args, '--channel') ?? kDefaultChannel;
  final github = GitHub();
  final tags = await github.releaseTags();
  final game = releasesOf(tags, UniversePart.game, channel: channel).firstOrNull;
  final online = releasesOf(tags, UniversePart.online).firstOrNull;

  void keepAsGood(Iterable<String> names) {
    Directory('$dir/last-good').createSync(recursive: true);
    for (final n in names) {
      File('$dir/$n').copySync('$dir/last-good/$n');
    }
  }

  Future<void> getOnline() async {
    await github.download(online!.tag, const [kOnlineDbName, 'online.json'], dir);
    keepAsGood(const [kOnlineDbName, 'online.json']);
    summary('Last online half: **${online.tag}**');
  }

  Future<void> getGame(List<String> extra) async {
    await github.download(game!.tag, [gameDbName(channel), 'game-$channel.json', ...extra], dir);
    summary('Last $channel game half: **${game.tag}**');
  }

  switch (option(args, '--for')) {
    case 'game':
      if (option(args, '--game-version') case final version? when option(args, '--allow-older') != 'true') {
        refuseOlderGame(tags, channel: channel, gameVersion: version);
      }
      if (game != null) {
        final checks = ['sim.json', 'ids-$channel.json'];
        await getGame(checks);
        keepAsGood([gameDbName(channel), 'game-$channel.json', ...checks]);
      }
      if (online != null) {
        await getOnline();
      } else if (channel != kDefaultChannel) {
        throw StateError('no online half is published yet: build the $kDefaultChannel game half first');
      }
      if (game == null && online == null) {
        if (newestSingleFile(tags) case final tag?) {
          await github.download(tag, const [kSingleDbName, 'corpus.json', 'sim.json'], dir);
          keepAsGood(const ['corpus.json', 'sim.json']);
          summary('Compared with the last single-file build: **$tag**');
        }
      }
      output('part', online == null ? 'both' : 'game');
    case 'online':
      if (game == null) throw StateError('no $channel game half is published yet: prices are matched to it');
      await getGame(const ['online-seed.json']);
      if (online != null) await getOnline();
    case 'app':
      if (game == null || online == null) {
        stdout.writeln('::warning::no game data is published yet');
        return;
      }
      await getGame(const []);
      await github.download(online.tag, const [kOnlineDbName, 'online.json'], dir);
      summary('Last online half: **${online.tag}**');
    case final other:
      stderr.writeln('--for must be game, online or app${other == null ? '' : ', not "$other"'}');
      exitCode = 2;
  }
}

/// The single file A.V.A before 1.105 reads, in [dir]: the newest LIVE and
/// online halves joined, else the last build from before there were halves.
/// False when nothing is published. Goes in phase 6.
Future<bool> downloadSingleFile(GitHub github, List<String> tags, String dir) async {
  final game = releasesOf(tags, UniversePart.game, channel: kDefaultChannel).firstOrNull;
  final online = releasesOf(tags, UniversePart.online).firstOrNull;
  if (game != null && online != null) {
    await github.download(game.tag, [gameDbName(kDefaultChannel), 'game-$kDefaultChannel.json'], dir);
    await github.download(online.tag, const [kOnlineDbName, 'online.json'], dir);
    await combineCorpusParts(dir);
    summary('Single file: **${game.tag}** with **${online.tag}**');
    return true;
  }
  final single = newestSingleFile(tags);
  if (single == null) return false;
  await github.download(single, const [kSingleDbName, 'corpus.json'], dir);
  summary('Single file: **$single**');
  return true;
}
