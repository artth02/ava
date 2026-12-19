import 'dart:convert';


import 'package:ava/game/data/db/universe_part.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_releases.dart';
import 'package:ava/game/data/lore/ingest/site_index.dart';
import 'package:ava/game/data/lore/sync/corpus_index.dart';
import 'package:flutter_test/flutter_test.dart';

CorpusBuildManifest _build(UniversePart part, int day, {int schema = 1}) => CorpusBuildManifest(
      corpusVersion: 11,
      schemaVersion: schema,
      gameVersion: '4.10.3-LIVE.13165946',
      sourceBuiltAt: DateTime.utc(2026, 12, day),
      dbBuiltAt: DateTime.utc(2026, 12, day, 6, 5),
      embeddingModel: 'm',
      counts: const {},
      bytes: 100 + day,
      sha256: 'a' * 64,
      chunksEmbedded: 0,
      chunksReused: 0,
      part: part,
      channel: part == UniversePart.game ? 'live' : null,
      changelog: part == UniversePart.game ? const {'ships': 7} : null,
      textsAt: part == UniversePart.online ? DateTime.utc(2026, 12, 1) : null,
      pricesAt: part == UniversePart.online ? DateTime.utc(2026, 12, day, 5) : null,
    );

void main() {
  const tags = [
    'v1.0.0',
    'corpus-4.10.3-LIVE.13165946-20261219-0146',
    'corpus-4.10.2-LIVE.12881860-20261101-0146',
    'online-20261219-0631',
    'game-live-4.10.3-LIVE.13165946-20261219-0700',
    'game-live-4.10.4-LIVE.13500000-20261220-0700',
    'game-ptu-5.0.0-PTU.13441759-20261221-0700',
    'online-20261220-0631',
  ];

  test('a build\'s own id is the tag it is found by', () {
    final game = CorpusRelease.parse(_build(UniversePart.game, 19).buildId)!;
    expect((game.part, game.channel, game.stamp), (UniversePart.game, 'live', '20261219-0605'));
    final online = CorpusRelease.parse(_build(UniversePart.online, 19).buildId)!;
    expect((online.part, online.channel, online.stamp), (UniversePart.online, null, '20261219-0605'));
  });

  test('releases are told apart by part and channel, newest first; app versions are none of them', () {
    expect(releasesOf(tags, UniversePart.game, channel: 'live').map((r) => r.tag),
        ['game-live-4.10.4-LIVE.13500000-20261220-0700', 'game-live-4.10.3-LIVE.13165946-20261219-0700']);
    expect(releasesOf(tags, UniversePart.game, channel: 'ptu'), hasLength(1));
    expect(releasesOf(tags, UniversePart.online).first.tag, 'online-20261220-0631');
    expect(() => releasesOf(tags, UniversePart.game), throwsArgumentError);
    expect(newestSingleFile(tags), 'corpus-4.10.3-LIVE.13165946-20261219-0146');
  });

  test('a game version is older by patch, then by build number', () {
    for (final (a, b, older) in const [
      ('4.9.5-LIVE.12000000', '4.10.0-LIVE.12100000', true),
      ('4.10.2-LIVE.12881860', '4.10.3-LIVE.13165946', true),
      ('4.10.3-LIVE.13165946', '4.10.2-LIVE.12881860', false),
      ('4.10.3-LIVE.13165945', '4.10.3-LIVE.13165946', true),
      ('4.10.3-LIVE.13165946', '4.10.3-LIVE.13165946', false),
      // A higher build number doesn't make an older patch newer.
      ('4.10.2-LIVE.19999999', '4.10.3-LIVE.13165946', true),
      ('4.10', '4.10.1-LIVE.12660092', true),
      ('4.10.3', '4.10.3-LIVE.13165946', false),
    ]) {
      expect(isOlderGameVersion(a, b), older, reason: '$a before $b');
    }
    expect(() => isOlderGameVersion('newest', '4.10.3'), throwsFormatException);
  });

  test('a game half older than the one published last in its channel is refused', () {
    void check(String version, {String channel = 'live', Iterable<String> among = tags}) =>
        refuseOlderGame(among, channel: channel, gameVersion: version);
    expect(() => check('4.10.3-LIVE.13165946'), throwsA(isA<StateError>().having(
        (e) => e.message, 'message', allOf(contains('4.10.4-LIVE.13500000'), contains('allow_older')))));
    check('4.10.4-LIVE.13500000');
    check('4.11.0-LIVE.13900000');
    check('4.10.3-LIVE.13165946', among: const ['corpus-4.10.4-LIVE.13500000-20261219-0146']);
    expect(() => check('4.10.4-PTU.13500000', channel: 'ptu'), throwsStateError);
    check('5.0.0-PTU.13441760', channel: 'ptu');
  });

  test('the last ten stay, and so does the newest of the format before', () {
    final builds = [for (var d = 28; d > 14; d--) _build(UniversePart.online, d, schema: d > 16 ? 2 : 1)];
    expect(releasesToDelete(builds), ['online-20261218-0605', 'online-20261217-0605', 'online-20261215-0605'],
        reason: 'the 16th is the newest an app on format 1 can open');
    expect(releasesToDelete(builds.take(10).toList()), isEmpty);
  });

  test('the site serves two formats at most', () {
    final served = servedBuilds([for (final (i, s) in [3, 3, 2, 1].indexed) _build(UniversePart.online, 20 - i, schema: s)]);
    expect(served.map((m) => (m.schemaVersion, m.dbBuiltAt.day)), [(3, 20), (2, 18)]);
  });

  test('builds use the newest released app that can publish, else the default branch', () {
    expect(buildRef(const ['v1.0.0', 'v1.101.9', 'game-live-x']), isNull);
    expect(buildRef(const ['v1.102.0', 'v1.110.0', 'v1.109.3', 'v2.0.0-beta']), 'v1.110.0');
  });

  test('the index names each build, its file and how to check both', () {
    final hash = 'b' * 64;
    final index = siteIndex([
      for (final kind in DataFile.values)
        (
          kind: kind,
          build: _build(kind == DataFile.game ? UniversePart.game : UniversePart.online, 19),
          file: (path: siteFilePath(hash), sha256: hash, bytes: 42),
          database: (sha256: 'a' * 64, bytes: 119),
        ),
    ], generatedAt: DateTime.utc(2026, 12, 19, 7));
    expect(index['format'], 2);
    expect((index['game'] as List).single, {
      'channel': 'live',
      'schema': 1,
      'buildId': 'game-live-4.10.3-LIVE.13165946-20261219-0605',
      'builtAt': '2026-12-19T06:05:00.000Z',
      'gameVersion': '4.10.3-LIVE.13165946',
      'p4Change': 13165946,
      'changelog': {'ships': 7},
      'file': {'path': 'files/$hash.sqlite.gz', 'sha256': hash, 'bytes': 42},
      'database': {'sha256': 'a' * 64, 'bytes': 119},
    });
    final online = (index['online'] as List).single as Map;
    expect(online['pricesAt'], '2026-12-19T05:00:00.000Z');
    expect(online.containsKey('channel'), isFalse);
    final articles = (index['articles'] as List).single as Map;
    expect(articles['builtAt'], '2026-12-01T00:00:00.000Z', reason: 'the same through every day\'s prices');
    // What writes it and what reads it agree.
    final read = CorpusIndex.parse(jsonEncode(index)).files;
    expect(read[DataFile.game]!.single.databaseBytes, 119);
    expect(read[DataFile.articles]!.single.builtAt, DateTime.utc(2026, 12));
  });
}
