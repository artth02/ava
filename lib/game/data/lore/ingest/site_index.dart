/// `data/index.json` on the product site: every file an app can download,
/// and how to check what arrived (`docs/corpus-auto-update-plan.md` §6.6).
/// `lib/game/data/lore/sync/corpus_index.dart` reads it.
library;

import '../../db/installed_data.dart';
import 'corpus_build.dart';

export '../../db/installed_data.dart' show DataFile;

/// The shape of `index.json`; an app that doesn't know it leaves it alone.
const int kSiteIndexFormat = 2;

/// A compressed database on the site, named by its own hash: a cache can
/// never pair a new index with an old file.
typedef SiteFile = ({String path, String sha256, int bytes});

/// The database inside a [SiteFile].
typedef SiteDatabase = ({String sha256, int bytes});

/// One file of a published [build].
typedef SiteEntry = ({DataFile kind, CorpusBuildManifest build, SiteFile file, SiteDatabase database});

String siteFilePath(String sha256) => 'files/$sha256.sqlite.gz';

/// [entries]: each served file, the newest format first within a kind and
/// channel. An app takes the first one whose `schema` it can open.
Map<String, dynamic> siteIndex(List<SiteEntry> entries, {required DateTime generatedAt}) {
  Map<String, dynamic> entry(SiteEntry e) {
    final m = e.build;
    return {
      'channel': ?m.channel,
      'schema': m.schemaVersion,
      'buildId': m.buildId,
      // Articles keep their date through every day's prices.
      'builtAt': (e.kind == DataFile.articles ? m.textsAt! : m.dbBuiltAt).toUtc().toIso8601String(),
      'gameVersion': m.gameVersion,
      if (e.kind == DataFile.game) 'p4Change': m.p4Change,
      'changelog': ?m.changelog,
      if (e.kind == DataFile.online) 'pricesAt': ?m.pricesAt?.toUtc().toIso8601String(),
      'file': {'path': e.file.path, 'sha256': e.file.sha256, 'bytes': e.file.bytes},
      'database': {'sha256': e.database.sha256, 'bytes': e.database.bytes},
    };
  }

  return {
    'format': kSiteIndexFormat,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    for (final kind in DataFile.values)
      kind.name: [for (final e in entries) if (e.kind == kind) entry(e)],
  };
}
