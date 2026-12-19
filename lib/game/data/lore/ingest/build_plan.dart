/// What the daily job builds (`docs/corpus-auto-update-plan.md` §6.5):
/// decided from what the sources have and what is already published. Pure
/// Dart; `tool/lore/plan_builds.dart` asks and starts the builds.
library;

import '../../db/universe_db_locator.dart';
import 'corpus_build.dart';
import 'extract_mining_source.dart';

/// How old a commit of the extract must be before it is built from: the API
/// serves the same data, and needs time to catch up.
const Duration kSettleTime = Duration(hours: 12);

/// How long a published version stands before a correction to its data is
/// built: a fix costs the API as much as a new version (about 620 requests),
/// and 4.10.3 had three in five weeks. A new version never waits for this.
const Duration kCorrectionInterval = Duration(days: 7);

/// How old the articles may get before they are fetched again.
const Duration kTextsMaxAge = Duration(days: 30);

/// One game half to build.
typedef GameBuild = ({String channel, String gameVersion, String sourceRevision});

/// What to do for the online half. [articles] also fetches the texts again,
/// and needs the embedding model for the new ones.
enum OnlineBuild { none, prices, articles }

class BuildPlan {
  const BuildPlan({required this.games, required this.online, required this.notes});

  final List<GameBuild> games;
  final OnlineBuild online;

  /// Why, one line per channel and one for the online half.
  final List<String> notes;
}

/// The title of the issue a stopped build opens. While it is open, the same
/// version and commit isn't built again: it would stop the same way, after
/// another 620 requests.
String stoppedTitle({required String channel, required String gameVersion, required String sourceRevision}) =>
    'Game data build stopped: $channel $gameVersion (${shortRevision(sourceRevision)})';

String shortRevision(String revision) => revision.length <= 10 ? revision : revision.substring(0, 10);

/// Whether [built] is [revision] or a later commit (a build started by hand
/// takes the newest, settled or not).
bool _holds(List<Map<String, dynamic>> commits, String? built, String revision) {
  final order = [for (final c in commits) c['sha']];
  final at = order.indexOf(built);
  return at >= 0 && at <= order.indexOf(revision);
}

/// [versions]: each channel's game versions, newest first; empty for one with
/// no data. [commits]: the extract's, newest first, as GitHub lists them.
/// [published]: the newest published game half per channel. [online]: the
/// newest published online half. [openIssues]: titles of the open issues.
BuildPlan planBuilds({
  required Map<String, List<String>> versions,
  required List<Map<String, dynamic>> commits,
  required Map<String, CorpusBuildManifest> published,
  required CorpusBuildManifest? online,
  required Set<String> openIssues,
  required DateTime now,
}) {
  final games = <GameBuild>[];
  final notes = <String>[];
  for (final MapEntry(key: channel, value: listed) in versions.entries) {
    final version = listed.firstOrNull;
    if (version == null) {
      notes.add('$channel: no data yet');
      continue;
    }
    final have = published[channel];
    final revision = settledRevision(commits, version, before: now.subtract(kSettleTime));
    if (revision == null) {
      notes.add('$channel: $version is listed, its data is still settling');
    } else if (have?.gameVersion == version && _holds(commits, have!.sourceRevision, revision)) {
      notes.add('$channel: $version (${shortRevision(have.sourceRevision!)}) is published');
    } else if (have?.gameVersion == version && now.difference(have!.dbBuiltAt) < kCorrectionInterval) {
      notes.add('$channel: $version was corrected (${shortRevision(revision)}), '
          'built once the published one is ${kCorrectionInterval.inDays} days old');
    } else if (openIssues.contains(
        stoppedTitle(channel: channel, gameVersion: version, sourceRevision: revision))) {
      notes.add('$channel: $version (${shortRevision(revision)}) stopped before, and its issue is still open');
    } else if (channel != kDefaultChannel && online == null) {
      // Its questions are checked against the online half, which is matched to LIVE.
      notes.add('$channel: $version waits for the first online half');
    } else {
      games.add((channel: channel, gameVersion: version, sourceRevision: revision));
      notes.add('$channel: build $version (${shortRevision(revision)}), '
          '${have == null ? 'the first' : have.gameVersion == version ? 'its data was corrected' : 'after ${have.gameVersion}'}');
    }
  }

  final OnlineBuild next;
  if (games.any((g) => g.channel == kDefaultChannel)) {
    // That build starts the online one when it's published: prices are
    // matched to the game half.
    next = OnlineBuild.none;
    notes.add('online: follows the $kDefaultChannel build');
  } else if (!published.containsKey(kDefaultChannel)) {
    next = OnlineBuild.none;
    notes.add('online: waits for a $kDefaultChannel game half');
  } else if (online?.textsAt case final at? when now.difference(at) < kTextsMaxAge) {
    next = OnlineBuild.prices;
    notes.add('online: prices and mining spots');
  } else {
    next = OnlineBuild.articles;
    notes.add('online: prices, mining spots and articles');
  }
  return BuildPlan(games: games, online: next, notes: notes);
}
