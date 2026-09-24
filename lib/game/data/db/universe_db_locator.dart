import 'dart:io';

import 'package:path/path.dart' as p;

/// Path to the placed universe corpus DB — built offline by
/// `tool/lore/build_universe_db.dart`. Checked first; a bundled seed (below)
/// is copied here once if nothing has been placed yet.
String universeDbPath(String appSupportDir) =>
    p.join(appSupportDir, 'universe', 'universe.sqlite');

/// A corpus shipped as a loose file next to `ava.exe` — added to the Windows
/// Release folder by `tool/release.sh windows` (if the maintainer ran
/// `tool/lore/refresh_corpus.ps1` first) so Inno Setup's `[Files]` wildcard
/// picks it up automatically. Never a Flutter asset: Drift needs a real file
/// path, not `rootBundle` bytes.
String bundledUniverseDbPath() =>
    p.join(p.dirname(Platform.resolvedExecutable), 'universe.sqlite');

/// Whether a corpus has been placed at [universeDbPath]. Missing is not an
/// error — lore reports "corpus not installed".
bool isInstalled(String appSupportDir) =>
    File(universeDbPath(appSupportDir)).existsSync();

/// Copies the bundled seed (if any) into [appSupportDir] the first time lore
/// looks for a corpus and finds nothing placed yet — the out-of-the-box copy
/// every installed user gets. A no-op once something is already placed
/// (a user-refreshed corpus always wins over the bundled seed, and an
/// in-place app update never overwrites one — refreshing after an update
/// is the same manual step a corpus refresh always was) and a no-op when
/// nothing was bundled (portable zip, dev builds, non-Windows).
///
/// [bundledPath] defaults to [bundledUniverseDbPath] — overridable so tests
/// don't depend on `Platform.resolvedExecutable`.
void seedBundledCorpusIfMissing(String appSupportDir, {String? bundledPath}) {
  if (isInstalled(appSupportDir)) return;
  final seed = File(bundledPath ?? bundledUniverseDbPath());
  if (!seed.existsSync()) return;
  final dest = File(universeDbPath(appSupportDir));
  dest.parent.createSync(recursive: true);
  seed.copySync(dest.path);
}
