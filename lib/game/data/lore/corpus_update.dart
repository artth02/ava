/// "Check for updates" for the game database (phase 4 of
/// `docs/corpus-refresh-plan.md`): only ever run when the pilot presses the
/// button, never on its own (decided 2026-10-25, so nothing calls the network
/// unasked). The corpus workflows publish each passing build to the public
/// site; this reads its `corpus.json`, downloads the matching
/// `universe.sqlite` beside the installed one, checks its size and SHA-256,
/// and swaps it in, keeping the old file to restore.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../db/universe_db_locator.dart' show gameDbName, kDefaultChannel, kOnlineDbName;
import 'ingest/corpus_build.dart';

/// Where published builds are served: the product site (GitHub Pages), which
/// is public even though the repository isn't. `.github/workflows/pages.yml`
/// puts the newest published build there (`tool/lore/assemble_site_data.dart`).
final Uri kCorpusUpdateBase = Uri.parse('https://artth02.github.io/ava/data/');

/// What a check found.
sealed class CorpusUpdateCheck {
  const CorpusUpdateCheck();
}

/// The installed database is the latest one published.
class CorpusUpToDate extends CorpusUpdateCheck {
  const CorpusUpToDate(this.latest);
  final CorpusBuildManifest latest;
}

/// A newer build this app can read.
class CorpusUpdateAvailable extends CorpusUpdateCheck {
  const CorpusUpdateAvailable(this.latest);
  final CorpusBuildManifest latest;
}

/// A newer build in a format this app can't open: update A.V.A first.
class CorpusNeedsNewerApp extends CorpusUpdateCheck {
  const CorpusNeedsNewerApp(this.latest);
  final CorpusBuildManifest latest;
}

/// Offline, the site down, or a manifest that doesn't parse.
class CorpusCheckFailed extends CorpusUpdateCheck {
  const CorpusCheckFailed(this.reason);
  final String reason;
}

/// Whether [latest] is worth installing over what [installed] (the open
/// database's `corpus_meta_table`: `gameVersion`, `dbBuiltAt`) holds: the
/// format must be the app's, and it must be another game version or a later
/// build. Nothing installed: anything readable is an update.
CorpusUpdateCheck judgeUpdate(
  CorpusBuildManifest latest, {
  required Map<String, String>? installed,
  required int appSchemaVersion,
}) {
  if (latest.schemaVersion > appSchemaVersion) return CorpusNeedsNewerApp(latest);
  // An older format than the app reads: the app's own seed is newer; nothing
  // to install.
  if (latest.schemaVersion < appSchemaVersion) return CorpusUpToDate(latest);
  if (installed == null) return CorpusUpdateAvailable(latest);
  if (installed['gameVersion'] != latest.gameVersion) return CorpusUpdateAvailable(latest);
  final builtAt = DateTime.tryParse(installed['dbBuiltAt'] ?? '');
  if (builtAt == null || latest.dbBuiltAt.isAfter(builtAt)) return CorpusUpdateAvailable(latest);
  return CorpusUpToDate(latest);
}

class CorpusUpdater {
  CorpusUpdater({
    required this.universeDir,
    required this.appSchemaVersion,
    http.Client? client,
    Uri? base,
  })  : _client = client ?? http.Client(),
        _base = base ?? kCorpusUpdateBase;

  /// `<app-support>/universe/`, holding `universe.sqlite`.
  final String universeDir;
  final int appSchemaVersion;
  final http.Client _client;
  final Uri _base;

  static const _timeout = Duration(seconds: 20);

  File get _current => File(p.join(universeDir, 'universe.sqlite'));
  File get _previous => File(p.join(universeDir, 'universe.previous.sqlite'));
  File get _part => File(p.join(universeDir, 'universe.download.part'));

  /// A previous database is kept to go back to.
  bool get canRestore => _previous.existsSync();

  /// Reads the published `corpus.json` and judges it against [installed].
  Future<CorpusUpdateCheck> check({required Map<String, String>? installed}) async {
    try {
      final res = await _client.get(_base.resolve('corpus.json')).timeout(_timeout);
      // Nothing published yet (or the site is between deploys).
      if (res.statusCode == 404) return const CorpusCheckFailed('no game data is published yet');
      if (res.statusCode != 200) {
        return CorpusCheckFailed('the update site answered HTTP ${res.statusCode}');
      }
      final latest = CorpusBuildManifest.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
      return judgeUpdate(latest, installed: installed, appSchemaVersion: appSchemaVersion);
    } on FormatException catch (e) {
      return CorpusCheckFailed('the published manifest is unreadable (${e.message})');
    } on TimeoutException {
      return const CorpusCheckFailed('the update site didn\'t answer');
    } on http.ClientException {
      return const CorpusCheckFailed('the update site can\'t be reached, check your internet connection');
    } on Exception catch (e) {
      return CorpusCheckFailed('couldn\'t reach the update site ($e)');
    }
  }

  /// Downloads [latest]'s database beside the installed one and checks it is
  /// exactly what the manifest says (size, SHA-256). Throws on any mismatch
  /// and leaves nothing behind; the installed database is never touched.
  Future<File> download(CorpusBuildManifest latest, {void Function(int received, int total)? onProgress}) async {
    Directory(universeDir).createSync(recursive: true);
    final part = _part;
    if (part.existsSync()) part.deleteSync();
    final res = await _client.send(http.Request('GET', _base.resolve('universe.sqlite'))).timeout(_timeout);
    if (res.statusCode != 200) {
      throw HttpException('the update site answered HTTP ${res.statusCode} for the database');
    }
    final sink = part.openWrite();
    final digest = _DigestSink();
    final hash = sha256.startChunkedConversion(digest);
    var received = 0;
    try {
      await for (final chunk in res.stream) {
        sink.add(chunk);
        hash.add(chunk);
        received += chunk.length;
        onProgress?.call(received, latest.bytes);
      }
      await sink.close();
      hash.close();
      if (received != latest.bytes) {
        throw StateError('downloaded $received bytes, the manifest says ${latest.bytes}');
      }
      if ('${digest.value}' != latest.sha256) {
        throw StateError('the download doesn\'t match the published SHA-256');
      }
      return part;
    } catch (_) {
      try {
        await sink.close();
      } catch (_) {}
      if (part.existsSync()) part.deleteSync();
      rethrow;
    }
  }

  /// Puts [downloaded] in place of the installed database, which becomes the
  /// previous one. The caller closes the open database first (Windows won't
  /// move an open file) and reopens it after. Installed halves
  /// (`refresh_corpus.ps1 -Install`) go: the app would open them before the
  /// file the pilot just asked for.
  void swapIn(File downloaded) {
    for (final half in [gameDbName(kDefaultChannel), kOnlineDbName]) {
      final file = File(p.join(universeDir, half));
      if (file.existsSync()) file.deleteSync();
    }
    if (_previous.existsSync()) _previous.deleteSync();
    if (_current.existsSync()) _current.renameSync(_previous.path);
    downloaded.renameSync(_current.path);
  }

  /// Goes back to the previous database; the current one becomes the
  /// previous, so it can be undone too. Same closing rule as [swapIn].
  void restorePrevious() {
    if (!canRestore) throw StateError('no previous database to restore');
    final swap = File(p.join(universeDir, 'universe.swap.tmp'));
    if (swap.existsSync()) swap.deleteSync();
    if (_current.existsSync()) _current.renameSync(swap.path);
    _previous.renameSync(_current.path);
    if (swap.existsSync()) swap.renameSync(_previous.path);
  }

  void close() => _client.close();
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
