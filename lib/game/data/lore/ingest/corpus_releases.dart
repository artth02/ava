/// How published builds are named and kept: each is a GitHub Release whose tag
/// is its build id (`CorpusBuildManifest.buildId`). Pure Dart; the tools in
/// `tool/lore/` do the talking to GitHub.
library;

import '../../db/universe_db_locator.dart';
import '../../db/universe_part.dart';
import 'corpus_build.dart';

/// The channels the game half is built for. One with no data yet is skipped.
const List<String> kBuiltChannels = [kDefaultChannel, 'ptu'];

/// Builds kept per part and channel; older releases are deleted.
const int kReleasesKept = 10;

/// Older file formats still served beside the newest, so an app that hasn't
/// updated keeps getting data it can open.
const int kSchemasServed = 2;

final _gameTag = RegExp(r'^game-([a-z]+)-(.+)-(\d{8}-\d{4})$');
final _onlineTag = RegExp(r'^online-(\d{8}-\d{4})$');

/// One published build, as its tag names it.
class CorpusRelease {
  const CorpusRelease._(this.tag, this.part, this.channel, this.gameVersion, this.stamp);

  final String tag;
  final UniversePart part;

  /// A game half's channel; null for the online half.
  final String? channel;

  /// The game version a game half holds; null for the online half.
  final String? gameVersion;

  /// When it was built, "yyyymmdd-hhmm" UTC: sorts by age.
  final String stamp;

  /// Null for any other release: an app version, or a single-file `corpus-…`.
  static CorpusRelease? parse(String tag) {
    if (_gameTag.firstMatch(tag) case final m?) {
      return CorpusRelease._(tag, UniversePart.game, m.group(1), m.group(2), m.group(3)!);
    }
    if (_onlineTag.firstMatch(tag) case final m?) {
      return CorpusRelease._(tag, UniversePart.online, null, null, m.group(1)!);
    }
    return null;
  }
}

/// The builds of [part] (and [channel], for a game half) among [tags], newest first.
List<CorpusRelease> releasesOf(Iterable<String> tags, UniversePart part, {String? channel}) {
  if ((part == UniversePart.game) != (channel != null)) {
    throw ArgumentError.value(channel, 'channel', 'a game half has one, the online half none');
  }
  return [
    for (final t in tags)
      if (CorpusRelease.parse(t) case final r? when r.part == part && r.channel == channel) r,
  ]..sort((a, b) => b.stamp.compareTo(a.stamp));
}

/// Throws when [gameVersion] is older than what [channel] has published:
/// the newest build is the one everybody gets, so it would take them back.
void refuseOlderGame(Iterable<String> tags, {required String channel, required String gameVersion}) {
  final last = releasesOf(tags, UniversePart.game, channel: channel).firstOrNull;
  if (last == null || !isOlderGameVersion(gameVersion, last.gameVersion!)) return;
  throw StateError('$gameVersion is older than ${last.gameVersion}, the $channel data published last '
      '(${last.tag}). To go back to it anyway, run corpus-game with "allow_older" ticked.');
}

/// The newest single-file build, from before the halves were published.
String? newestSingleFile(Iterable<String> tags) =>
    ([for (final t in tags) if (t.startsWith('corpus-')) t]..sort((a, b) => _stampOf(b).compareTo(_stampOf(a)))).firstOrNull;

String _stampOf(String tag) => RegExp(r'\d{8}-\d{4}$').stringMatch(tag) ?? '';

/// What the site serves of one part and channel: the newest build of each of
/// the [kSchemasServed] newest formats. [newestFirst] in age order.
List<CorpusBuildManifest> servedBuilds(Iterable<CorpusBuildManifest> newestFirst) {
  final bySchema = <int, CorpusBuildManifest>{};
  for (final m in newestFirst) {
    bySchema.putIfAbsent(m.schemaVersion, () => m);
  }
  final schemas = bySchema.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final s in schemas.take(kSchemasServed)) bySchema[s]!];
}

/// The tags of [newestFirst] (one part and channel) to delete: past the
/// newest [kReleasesKept], and not served.
List<String> releasesToDelete(List<CorpusBuildManifest> newestFirst) {
  final served = {for (final m in servedBuilds(newestFirst)) m.buildId};
  return [
    for (final m in newestFirst.skip(kReleasesKept))
      if (!served.contains(m.buildId)) m.buildId,
  ];
}

/// The first app version whose tools publish the halves.
const String kFirstPublishingVersion = '1.102.0';

/// The code to build with: the newest released app ([tags] like "v1.102.0"),
/// so released apps can always read the result, or null (the default branch)
/// before one knows how.
String? buildRef(Iterable<String> tags) {
  List<int>? parse(String v) {
    final m = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$').firstMatch(v);
    return m == null ? null : [for (var i = 1; i <= 3; i++) int.parse(m.group(i)!)];
  }

  int compare(List<int> a, List<int> b) {
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i].compareTo(b[i]);
    }
    return 0;
  }

  final first = parse(kFirstPublishingVersion)!;
  final known = [
    for (final t in tags)
      if (t.startsWith('v'))
        if (parse(t) case final v? when compare(v, first) >= 0) (t, v),
  ]..sort((a, b) => compare(b.$2, a.$2));
  return known.firstOrNull?.$1;
}
