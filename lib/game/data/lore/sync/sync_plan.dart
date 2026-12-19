/// What to download: decided from the index and what is in use. Pure.
library;

import '../../db/installed_data.dart';
import 'corpus_index.dart';

/// What a file in use says about itself.
typedef InUse = ({DateTime builtAt, bool holdsArticles});

/// What to do about the published data.
sealed class CorpusUpdateCheck {
  const CorpusUpdateCheck();
}

/// What is installed is the latest.
class CorpusUpToDate extends CorpusUpdateCheck {
  const CorpusUpToDate();
}

/// [files] are newer than what is installed, and this app reads them.
class CorpusUpdateAvailable extends CorpusUpdateCheck {
  CorpusUpdateAvailable(this.files) {
    if (files.isEmpty) throw ArgumentError('an update with nothing in it');
  }

  final List<PublishedFile> files;

  PublishedFile? get game => files.where((f) => f.kind == DataFile.game).firstOrNull;

  /// To download, all of them.
  int get bytes => files.fold(0, (sum, f) => sum + f.bytes);
}

/// The game data is only published in a format this app can't open.
class CorpusNeedsNewerApp extends CorpusUpdateCheck {
  const CorpusNeedsNewerApp(this.gameVersion);
  final String gameVersion;
}

/// Offline, the site down, or an index that doesn't read.
class CorpusCheckFailed extends CorpusUpdateCheck {
  const CorpusCheckFailed(this.reason);
  final String reason;
}

/// Newer files only, and only [channel]'s. [inUse]: what is open now, by kind.
/// [rejected]: databases (SHA-256) that failed here before, or that the pilot
/// went back from.
CorpusUpdateCheck planSync(
  CorpusIndex index, {
  required Map<DataFile, InUse> inUse,
  required String channel,
  required int gameSchema,
  required int onlineSchema,
  Iterable<String> rejected = const [],
}) {
  List<PublishedFile> published(DataFile kind) =>
      [for (final f in index.files[kind] ?? const <PublishedFile>[]) if (kind != DataFile.game || f.channel == channel) f];
  PublishedFile? readable(DataFile kind) => published(kind)
      .where((f) => f.schema == (kind == DataFile.game ? gameSchema : onlineSchema))
      .firstOrNull;
  bool newer(PublishedFile? f, DataFile kind) =>
      f != null && !rejected.contains(f.databaseSha256) && (inUse[kind]?.builtAt.isBefore(f.builtAt) ?? true);

  final game = readable(DataFile.game);
  final files = [if (newer(game, DataFile.game)) game!];
  if (files.isEmpty && !inUse.containsKey(DataFile.game)) {
    // Prices with no game data to go with them answer nothing.
    final other = published(DataFile.game).where((f) => f.schema > gameSchema).firstOrNull;
    if (other != null) return CorpusNeedsNewerApp(other.gameVersion);
    return const CorpusCheckFailed('none is published for this version of A.V.A yet');
  }

  final online = readable(DataFile.online);
  final newOnline = newer(online, DataFile.online);
  if (newOnline) files.add(online!);
  final articles = readable(DataFile.articles);
  // An online half from a build holds its own articles; the one replacing it
  // doesn't.
  final heldByOnline = !newOnline && (inUse[DataFile.online]?.holdsArticles ?? false);
  if (!heldByOnline && newer(articles, DataFile.articles)) files.add(articles!);

  if (files.isNotEmpty) return CorpusUpdateAvailable(files);
  final latest = published(DataFile.game).firstOrNull;
  return latest != null && latest.schema > gameSchema && game == null
      ? CorpusNeedsNewerApp(latest.gameVersion)
      : const CorpusUpToDate();
}
