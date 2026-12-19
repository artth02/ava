/// The daily question: is there game data to build? Asks the wiki for its
/// game versions, the extract for its commits and GitHub for what is
/// published, and decides (`build_plan.dart`). About five requests.
///
///   dart run tool/lore/plan_builds.dart            # say it
///   dart run tool/lore/plan_builds.dart --start    # and start the builds
///
/// `.github/workflows/corpus-watch.yml` runs it every day.
library;

import 'package:ava/game/data/db/universe_part.dart';
import 'package:ava/game/data/lore/ingest/build_plan.dart';
import 'package:ava/game/data/lore/ingest/corpus_releases.dart';
import 'package:ava/game/data/lore/ingest/star_citizen_wiki_source.dart';

import 'github.dart';

Future<void> main(List<String> args) async {
  final github = GitHub();
  final tags = await github.releaseTags();

  final versions = <String, List<String>>{};
  final client = StarCitizenWikiClient();
  try {
    for (final channel in kBuiltChannels) {
      versions[channel] = [for (final v in await client.fetchGameVersions(channel)) '${v['code']}'];
    }
  } finally {
    client.close();
  }
  if (versions.values.every((v) => v.isEmpty)) {
    throw StateError('the wiki lists no game version for any channel: the API changed shape');
  }

  final online = releasesOf(tags, UniversePart.online).firstOrNull;
  final plan = planBuilds(
    versions: versions,
    commits: await fetchExtractCommits(),
    published: {
      for (final channel in kBuiltChannels)
        if (releasesOf(tags, UniversePart.game, channel: channel).firstOrNull case final r?)
          channel: await github.manifest(r),
    },
    online: online == null ? null : await github.manifest(online),
    openIssues: await github.openIssueTitles(),
    now: DateTime.now().toUtc(),
  );
  for (final note in plan.notes) {
    summary('- $note');
  }
  if (!args.contains('--start')) return;

  final ref = buildRef(tags) ?? '';
  for (final g in plan.games) {
    await github.startWorkflow('corpus-game.yml', {
      'channel': g.channel,
      'game_version': g.gameVersion,
      'source_revision': g.sourceRevision,
      'ref': ref,
    });
  }
  if (plan.online != OnlineBuild.none) {
    await github.startWorkflow('corpus-online.yml', {
      'articles': '${plan.online == OnlineBuild.articles}',
      'ref': ref,
    });
  }
}
