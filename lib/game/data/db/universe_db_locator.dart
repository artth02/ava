import 'dart:io';

import 'package:path/path.dart' as p;

/// Path to the placed universe corpus DB — built offline by
/// `tool/lore/build_universe_db.dart`, never bundled as a Flutter asset.
/// Mirrors the whisper/sherpa/embedding model placement convention.
String universeDbPath(String appSupportDir) =>
    p.join(appSupportDir, 'universe', 'universe.sqlite');

/// Whether a corpus has been placed at [universeDbPath]. Missing is not an
/// error — lore reports "corpus not installed".
bool isInstalled(String appSupportDir) =>
    File(universeDbPath(appSupportDir)).existsSync();
