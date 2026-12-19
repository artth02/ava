import 'dart:io';

import 'package:ava/game/data/db/universe_part.dart';
import 'package:ava/game/data/lore/ingest/build_plan.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:flutter_test/flutter_test.dart';

const _v3 = '4.10.3-LIVE.13165946';
const _v4 = '4.10.4-LIVE.13500000';
const _ptu = '5.0.0-PTU.13441759';
final _now = DateTime.utc(2026, 12, 19, 6, 23);

/// A commit as GitHub lists it, [hours] old.
Map<String, dynamic> _commit(String sha, String version, {required int hours}) => {
      'sha': sha,
      'commit': {
        'message': '$version\n\nextracted',
        'committer': {'date': _now.subtract(Duration(hours: hours)).toIso8601String()},
      },
    };

CorpusBuildManifest _game(String version, String revision, {String channel = 'live', int daysOld = 8}) => CorpusBuildManifest(
      corpusVersion: 11,
      schemaVersion: 10,
      gameVersion: version,
      sourceBuiltAt: _now.subtract(Duration(days: daysOld)),
      dbBuiltAt: _now.subtract(Duration(days: daysOld)),
      embeddingModel: 'm',
      counts: const {},
      bytes: 1,
      sha256: 'a' * 64,
      chunksEmbedded: 0,
      chunksReused: 0,
      part: UniversePart.game,
      channel: channel,
      sourceRevision: revision,
    );

CorpusBuildManifest _online({required int textsDaysOld}) => CorpusBuildManifest(
      corpusVersion: 11,
      schemaVersion: 1,
      gameVersion: _v3,
      sourceBuiltAt: _now,
      dbBuiltAt: _now,
      embeddingModel: 'm',
      counts: const {},
      bytes: 1,
      sha256: 'a' * 64,
      chunksEmbedded: 0,
      chunksReused: 0,
      part: UniversePart.online,
      textsAt: _now.subtract(Duration(days: textsDaysOld)),
    );

BuildPlan _plan({
  List<String> live = const [_v3],
  List<String> ptu = const [],
  List<Map<String, dynamic>>? commits,
  Map<String, CorpusBuildManifest>? published,
  CorpusBuildManifest? online,
  bool noOnline = false,
  Set<String> openIssues = const {},
}) =>
    planBuilds(
      versions: {'live': live, 'ptu': ptu},
      commits: commits ?? [_commit('rev3', _v3, hours: 200)],
      published: published ?? {'live': _game(_v3, 'rev3')},
      online: noOnline ? null : online ?? _online(textsDaysOld: 3),
      openIssues: openIssues,
      now: _now,
    );

void main() {
  test('nothing new: only the day\'s prices; an empty PTU is skipped', () {
    final plan = _plan();
    expect(plan.games, isEmpty);
    expect(plan.online, OnlineBuild.prices);
    expect(plan.notes, contains('ptu: no data yet'));
  });

  test('a new version is built, and its prices follow it instead of racing it', () {
    final plan = _plan(
      live: [_v4, _v3],
      commits: [_commit('rev4', _v4, hours: 20), _commit('rev3', _v3, hours: 200)],
    );
    expect(plan.games, [(channel: 'live', gameVersion: _v4, sourceRevision: 'rev4')]);
    expect(plan.online, OnlineBuild.none);
  });

  test('a version whose data was corrected is built again', () {
    final plan = _plan(commits: [_commit('rev3b', _v3, hours: 13), _commit('rev3', _v3, hours: 200)]);
    expect(plan.games.single.sourceRevision, 'rev3b');
  });

  test('corrections are built a week apart; a new version never waits for that', () {
    final corrected = [_commit('rev3b', _v3, hours: 13), _commit('rev3', _v3, hours: 200)];
    final early = _plan(commits: corrected, published: {'live': _game(_v3, 'rev3', daysOld: 6)});
    expect(early.games, isEmpty);
    expect(early.online, OnlineBuild.prices, reason: 'prices go on every day');
    expect(early.notes.first, contains('was corrected'));
    expect(_plan(commits: corrected, published: {'live': _game(_v3, 'rev3', daysOld: 7)}).games, hasLength(1));

    final next = _plan(
      live: [_v4, _v3],
      commits: [_commit('rev4', _v4, hours: 13), ...corrected],
      published: {'live': _game(_v3, 'rev3', daysOld: 1)},
    );
    expect(next.games.single.gameVersion, _v4);
  });

  test('a commit under 12 hours old waits: the API may not serve it yet', () {
    expect(_plan(commits: [_commit('rev3b', _v3, hours: 11), _commit('rev3', _v3, hours: 200)]).games, isEmpty);
    final fresh = _plan(live: [_v4, _v3], commits: [_commit('rev4', _v4, hours: 1), _commit('rev3', _v3, hours: 200)]);
    expect(fresh.games, isEmpty);
    expect(fresh.online, OnlineBuild.prices, reason: 'prices don\'t wait for the new version');
  });

  test('a newer commit already built by hand is not replaced by an older one', () {
    final plan = _plan(
      commits: [_commit('rev3b', _v3, hours: 2), _commit('rev3', _v3, hours: 200)],
      published: {'live': _game(_v3, 'rev3b')},
    );
    expect(plan.games, isEmpty);
  });

  test('a build that stopped isn\'t tried again while its issue is open, but a correction to it is', () {
    final commits = [_commit('rev4', _v4, hours: 20)];
    final issue = stoppedTitle(channel: 'live', gameVersion: _v4, sourceRevision: 'rev4');
    expect(_plan(live: [_v4], commits: commits, openIssues: {issue}).games, isEmpty);
    expect(
        _plan(live: [_v4], commits: [_commit('rev4b', _v4, hours: 14), ...commits], openIssues: {issue})
            .games
            .single
            .sourceRevision,
        'rev4b');
  });

  test('the first PTU version is built like any other, next to the day\'s prices', () {
    final plan = _plan(ptu: [_ptu], commits: [_commit('revP', _ptu, hours: 20), _commit('rev3', _v3, hours: 200)]);
    expect(plan.games, [(channel: 'ptu', gameVersion: _ptu, sourceRevision: 'revP')]);
    expect(plan.online, OnlineBuild.prices);
  });

  test('the very first day: LIVE first, PTU once there is an online half to check it with', () {
    final plan = _plan(
      ptu: [_ptu],
      commits: [_commit('revP', _ptu, hours: 20), _commit('rev3', _v3, hours: 200)],
      published: const {},
      noOnline: true,
    );
    expect(plan.games.single.channel, 'live');
    expect(plan.online, OnlineBuild.none);
  });

  test('articles come along once they are a month old, or when there are none', () {
    expect(_plan(online: _online(textsDaysOld: 29)).online, OnlineBuild.prices);
    expect(_plan(online: _online(textsDaysOld: 30)).online, OnlineBuild.articles);
    expect(_plan(noOnline: true).online, OnlineBuild.articles);
  });

  test('the issue a stopped build opens has the title the plan looks for', () {
    final action = File('.github/actions/corpus-issue/action.yml').readAsStringSync();
    expect(action, contains(r'title="Game data build stopped: $CHANNEL $(jq -r .gameVersion "$m") '
        r'''($(jq -r '.sourceRevision[0:10]' "$m"))"'''));
    expect(stoppedTitle(channel: 'live', gameVersion: _v3, sourceRevision: '997c6a2e22ffff'),
        'Game data build stopped: live $_v3 (997c6a2e22)');
  });

  test('no workflow sets CHANNEL: flutter-action would take it for Flutter\'s own channel', () {
    final workflows = Directory('.github/workflows').listSync().whereType<File>();
    expect(workflows, isNotEmpty);
    for (final file in workflows) {
      expect(RegExp(r'^\s*CHANNEL:', multiLine: true).hasMatch(file.readAsStringSync()), isFalse, reason: file.path);
    }
  });
}
