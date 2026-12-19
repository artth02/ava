/// `data/index.json` on the product site: every build an app can download,
/// and how to check what arrived (`docs/corpus-auto-update-plan.md` §6.6).
library;

import '../../db/universe_part.dart';
import 'corpus_build.dart';

/// The shape of `index.json`; an app that doesn't know it leaves it alone.
const int kSiteIndexFormat = 2;

/// A compressed database on the site, named by its own hash: a cache can
/// never pair a new index with an old file.
typedef SiteFile = ({String path, String sha256, int bytes});

String siteFilePath(String sha256) => 'files/$sha256.sqlite.gz';

/// [builds]: each served build and its file, the newest format first within a
/// part and channel. An app takes the first one whose `schema` it can open.
Map<String, dynamic> siteIndex(List<(CorpusBuildManifest, SiteFile)> builds, {required DateTime generatedAt}) {
  Map<String, dynamic> entry(CorpusBuildManifest m, SiteFile f) => {
        'channel': ?m.channel,
        'schema': m.schemaVersion,
        'buildId': m.buildId,
        'builtAt': m.dbBuiltAt.toUtc().toIso8601String(),
        'gameVersion': m.gameVersion,
        if (m.part == UniversePart.game) 'p4Change': m.p4Change,
        'changelog': ?m.changelog,
        'pricesAt': ?m.pricesAt?.toUtc().toIso8601String(),
        'textsAt': ?m.textsAt?.toUtc().toIso8601String(),
        'file': {'path': f.path, 'sha256': f.sha256, 'bytes': f.bytes},
        'database': {'sha256': m.sha256, 'bytes': m.bytes},
      };
  return {
    'format': kSiteIndexFormat,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'game': [for (final (m, f) in builds) if (m.part == UniversePart.game) entry(m, f)],
    'online': [for (final (m, f) in builds) if (m.part == UniversePart.online) entry(m, f)],
  };
}
