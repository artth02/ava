/// The few things the publishing tools ask GitHub for, through the `gh`
/// command (signed in by GH_TOKEN in CI). The repository is
/// `GITHUB_REPOSITORY`, or the checkout's own.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/db/universe_part.dart';
import 'package:ava/game/data/lore/ingest/corpus_build.dart';
import 'package:ava/game/data/lore/ingest/corpus_manifest.dart' show kScWikiUserAgent;
import 'package:ava/game/data/lore/ingest/corpus_releases.dart';
import 'package:ava/game/data/lore/ingest/extract_mining_source.dart' show kExtractRepo;
import 'package:http/http.dart' as http;

class GitHub {
  GitHub({String? repo}) : _repo = repo ?? Platform.environment['GITHUB_REPOSITORY'];

  final String? _repo;

  Future<String> _gh(List<String> args) async {
    final run = await Process.run('gh', [...args, if (_repo case final r?) ...['-R', r]],
        stdoutEncoding: utf8, stderrEncoding: utf8);
    if (run.exitCode != 0) throw ProcessException('gh', args, '${run.stderr}', run.exitCode);
    return run.stdout as String;
  }

  /// Every published release's tag. Drafts aren't published.
  Future<List<String>> releaseTags() async => [
        for (final r in jsonDecode(await _gh(
            ['release', 'list', '--limit', '1000', '--exclude-drafts', '--json', 'tagName'])) as List)
          (r as Map)['tagName'] as String,
      ];

  /// The assets of [tag] called [names], into [dir].
  Future<void> download(String tag, List<String> names, String dir) async {
    Directory(dir).createSync(recursive: true);
    await _gh(['release', 'download', tag, '-D', dir, '--clobber', for (final n in names) ...['-p', n]]);
    for (final n in names) {
      // gh only fails when no pattern matched at all.
      if (!File('$dir/$n').existsSync()) throw StateError('release $tag has no $n');
    }
  }

  /// The manifest of a published half.
  Future<CorpusBuildManifest> manifest(CorpusRelease release) async => CorpusBuildManifest.parse(await _gh([
        'release', 'download', release.tag, '-O', '-', '-p',
        manifestName(release.part, channel: release.channel), //
      ]));

  Future<void> publish(String tag, {required String title, required String notesFile, required List<String> files}) =>
      _gh(['release', 'create', tag, ...files, '--title', title, '--notes-file', notesFile, '--latest=false']);

  Future<void> deleteRelease(String tag) => _gh(['release', 'delete', tag, '--yes', '--cleanup-tag']);

  Future<Set<String>> openIssueTitles() async => {
        for (final i in jsonDecode(
            await _gh(['issue', 'list', '--state', 'open', '--limit', '1000', '--json', 'title'])) as List)
          (i as Map)['title'] as String,
      };

  Future<void> openIssue(String title, String body) => _gh(['issue', 'create', '--title', title, '--body', body]);

  /// Starts a workflow on the default branch.
  Future<void> startWorkflow(String file, [Map<String, String> inputs = const {}]) =>
      _gh(['workflow', 'run', file, for (final i in inputs.entries) ...['-f', '${i.key}=${i.value}']]);
}

/// The extract's commits, newest first. GH_TOKEN (set in CI) only lifts
/// GitHub's hourly limit for shared addresses.
Future<List<Map<String, dynamic>>> fetchExtractCommits() async {
  final token = Platform.environment['GH_TOKEN'] ?? '';
  final url = Uri.parse('https://api.github.com/repos/$kExtractRepo/commits?per_page=100');
  final res = await http.get(url, headers: {
    'Accept': 'application/vnd.github+json',
    'User-Agent': kScWikiUserAgent,
    if (token.isNotEmpty) 'Authorization': 'Bearer $token',
  });
  if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode} for $url');
  return (jsonDecode(res.body) as List).cast<Map<String, dynamic>>();
}

/// "game-live.json", "online.json".
String manifestName(UniversePart part, {String? channel}) =>
    part == UniversePart.game ? 'game-$channel.json' : 'online.json';

/// Adds a line to the run's summary page, in CI.
void summary(String line) {
  stdout.writeln(line);
  final path = Platform.environment['GITHUB_STEP_SUMMARY'];
  if (path != null) File(path).writeAsStringSync('$line\n\n', mode: FileMode.append);
}

/// Hands a value to the workflow's next steps, in CI.
void output(String name, String value) {
  final path = Platform.environment['GITHUB_OUTPUT'];
  if (path != null) File(path).writeAsStringSync('$name=$value\n', mode: FileMode.append);
}

/// `--name value` of [args].
String? option(List<String> args, String name) {
  final i = args.indexOf(name);
  return i < 0 || i + 1 >= args.length || args[i + 1].isEmpty ? null : args[i + 1];
}
