/// The app's `universe/` folder: which files are in use, the one before, and
/// what to clear away.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import '../../db/installed_data.dart';
import '../../db/universe_db_locator.dart';
import 'corpus_index.dart';

class CorpusStore {
  CorpusStore(this.dir);

  /// `<app-support>/universe/`.
  final String dir;

  InstalledData get installed => InstalledData.read(dir);

  /// Where [f]'s database goes: a name no other content ever has.
  String pathOf(PublishedFile f) => p.join(dir, _nameOf(f));

  String _nameOf(PublishedFile f) =>
      '${dataKey(f.kind, channel: f.channel ?? '')}-${f.databaseSha256.substring(0, 12)}.sqlite';

  /// Puts [files] in use, all in one write. The game file they replace is kept
  /// to go back to.
  void use(List<PublishedFile> files) {
    final was = installed;
    final current = {...was.current};
    final previous = {...was.previous};
    for (final f in files) {
      if (!File(pathOf(f)).existsSync()) throw StateError('${pathOf(f)} isn\'t there to use');
      final key = dataKey(f.kind, channel: f.channel ?? '');
      final next = InstalledFile(file: _nameOf(f), sha256: f.databaseSha256, gameVersion: f.gameVersion);
      if (was.current[key] case final old? when f.kind == DataFile.game && old.file != next.file) {
        previous[key] = old;
      }
      current[key] = next;
    }
    was.copyWith(current: current, previous: previous).write(dir);
  }

  /// Never downloads [f] again: it didn't open here.
  void reject(PublishedFile f) {
    final was = installed;
    if (was.rejected.contains(f.databaseSha256)) return;
    was.copyWith(rejected: [...was.rejected, f.databaseSha256]).write(dir);
  }

  /// The game version "Restore previous version" goes back to; null when there
  /// is none.
  String? previousVersion(String channel) {
    final previous = installed.previous[dataKey(DataFile.game, channel: channel)];
    return previous != null && File(p.join(dir, previous.file)).existsSync() ? previous.gameVersion : null;
  }

  /// Goes back to the game file before this one, which stays away until a
  /// newer one is published. Doing it again undoes it.
  void restorePrevious(String channel) {
    final key = dataKey(DataFile.game, channel: channel);
    final was = installed;
    final back = was.previous[key];
    final from = was.current[key];
    if (previousVersion(channel) == null || back == null || from == null) {
      throw StateError('no previous $channel game data to restore');
    }
    was.copyWith(
      current: {...was.current, key: back},
      previous: {...was.previous, key: from},
      rejected: [for (final r in was.rejected) if (r != back.sha256) r, from.sha256],
    ).write(dir);
  }

  /// What is in use doesn't open any more (a damaged disk): the previous game
  /// file takes over if there is one, and the rest is fetched again.
  void dropCurrent(String channel) {
    final key = dataKey(DataFile.game, channel: channel);
    final was = installed;
    for (final f in was.current.values) {
      try {
        File(p.join(dir, f.file)).deleteSync();
      } on FileSystemException {
        // Gone already, or held by something else: no longer used either way.
      }
    }
    final back = was.previous[key];
    was.copyWith(current: {key: ?back}, previous: {...was.previous}..remove(key)).write(dir);
  }

  static final _ours = RegExp(r'^(game-[a-z]+|online|articles)-[0-9a-f]{12}\.sqlite(\.gz\.part|\.new)?$');

  /// Deletes what is no longer needed: files neither in use nor [keep] (still
  /// to be used, or half downloaded), and, once downloaded data is in use,
  /// what earlier versions put here. A file still open stays until next time.
  void cleanUp({Iterable<PublishedFile> keep = const []}) {
    final folder = Directory(dir);
    if (!folder.existsSync()) return;
    final now = installed;
    final wanted = {
      for (final f in [...now.current.values, ...now.previous.values]) f.file,
      for (final f in keep) ...[_nameOf(f), '${_nameOf(f)}.gz.part'],
    };
    final superseded = {
      if (now.current.keys.any((k) => k.startsWith('game-'))) ...{
        kSingleDbName, 'universe.previous.sqlite', 'universe.download.part', 'universe.swap.tmp', //
      },
      for (final k in now.current.keys) '$k.sqlite',
    };
    for (final file in folder.listSync().whereType<File>()) {
      final name = p.basename(file.path);
      if (!superseded.contains(name) && (!_ours.hasMatch(name) || wanted.contains(name))) continue;
      try {
        file.deleteSync();
      } on FileSystemException {
        // Still open: Windows won't let it go before it is closed.
      }
    }
  }
}
