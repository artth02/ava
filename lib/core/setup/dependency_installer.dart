import 'dart:async';
import 'dart:io';

import 'package:archive/archive_io.dart' show extractFileToDisk;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'artifact_manifest.dart';
import 'bpe_vocab.dart';
import 'dependency.dart';
import 'dependency_probe.dart';

/// Downloads one [DependencyId] (per `kManifest`) and puts it where the app looks
/// for it, reporting progress.
abstract interface class DependencyInstaller {
  /// Ends with a [DownloadPhase.done] tick once the piece is in place. Errors
  /// surface as stream errors (`StateError` / `HttpException` with a readable
  /// message). Cancelling the subscription during the download stops it and
  /// leaves no partial files behind.
  Stream<DownloadProgress> install(DependencyId id);
}

/// Unpacks an archive into a folder.
typedef ExtractArchive = Future<void> Function(String archive, String intoDir);

/// `.tar.bz2` / `.tar.gz` through the system `tar` (bsdtar on Windows 10+, and on
/// macOS and Linux; it detects the compression itself). It streams, where the
/// `archive` package would hold ~350 MB of Kokoro in memory.
Future<void> _tarExtract(String archive, String into) async {
  final result = await Process.run('tar', ['-xf', archive, '-C', into]);
  if (result.exitCode != 0) {
    throw StateError('unpacking failed (tar exit ${result.exitCode}): '
        '${(result.stderr as String).trim()}');
  }
}

Future<void> _zipExtract(String archive, String into) =>
    extractFileToDisk(archive, into);

class HttpDependencyInstaller implements DependencyInstaller {
  HttpDependencyInstaller({
    Future<String> Function()? rootDir,
    DependencyProbe? probe,
    http.Client Function()? clientFactory,
    ExtractArchive? extractTar,
    ExtractArchive? extractZip,
    TargetOs? os,
  })  : _root = rootDir ?? _appSupport,
        _probe = probe ?? DiskDependencyProbe(appSupportDir: rootDir),
        _clientFactory = clientFactory ?? http.Client.new,
        _extractTar = extractTar ?? _tarExtract,
        _extractZip = extractZip ?? _zipExtract,
        _os = os ?? currentTargetOs();

  final Future<String> Function() _root;
  final DependencyProbe _probe;
  final http.Client Function() _clientFactory;
  final ExtractArchive _extractTar;
  final ExtractArchive _extractZip;
  final TargetOs _os;

  static Future<String> _appSupport() async =>
      (await getApplicationSupportDirectory()).path;

  /// An `async*` generator alone can't honour a cancel while it waits for the
  /// next chunk: cancel() only takes effect at a `yield`, so a stalled download
  /// would hold the partial file open until the server sent something. This
  /// wrapper tells the generator, which ends its chunk stream at once; the
  /// cancel() future completes once the generator has cleaned up.
  @override
  Stream<DownloadProgress> install(DependencyId id) {
    final cancelled = Completer<void>();
    StreamSubscription<DownloadProgress>? run;
    late final StreamController<DownloadProgress> out;
    out = StreamController<DownloadProgress>(
      onListen: () => run = _install(id, cancelled.future)
          .listen(out.add, onError: out.addError, onDone: out.close),
      onPause: () => run?.pause(),
      onResume: () => run?.resume(),
      onCancel: () {
        if (!cancelled.isCompleted) cancelled.complete();
        return run?.cancel();
      },
    );
    return out.stream;
  }

  Stream<DownloadProgress> _install(
      DependencyId id, Future<void> cancelled) async* {
    final entry = kManifest[id]!;
    final artifacts = entry.artifactsFor(_os);
    if (artifacts.isEmpty) {
      throw StateError('${entry.spec.title} cannot be installed automatically '
          'on this system');
    }
    final dir = p.join(await _root(), entry.installSubdir);
    Directory(dir).createSync(recursive: true);

    // Only when every size is pinned is a percentage honest.
    final total = artifacts.every((a) => a.sizeBytes > 0)
        ? artifacts.fold<int>(0, (sum, a) => sum + a.sizeBytes)
        : null;
    var finished = 0; // bytes of the artifacts already in place
    final isArchive = entry.kind != InstallKind.looseFiles;
    final leftovers = <File>[]; // partial files and the archive: never kept

    yield const DownloadProgress(phase: DownloadPhase.connecting);
    final client = _clientFactory();
    try {
      for (final a in artifacts) {
        final dest = File(p.join(dir, a.destName));
        // A loose file that an earlier attempt finished stays: a retry after a
        // failure does not start the big weights over.
        if (!isArchive &&
            dest.existsSync() &&
            dest.lengthSync() > 0 &&
            (a.sizeBytes == 0 || dest.lengthSync() == a.sizeBytes)) {
          finished += dest.lengthSync();
          continue;
        }

        final target = isArchive ? dest : File('${dest.path}.part');
        leftovers.add(target);
        final res = await client.send(http.Request('GET', Uri.parse(a.url)));
        if (res.statusCode == 404 && a.optional) {
          continue; // e.g. bpe.model is not published for every model
        }
        if (res.statusCode != 200) {
          throw HttpException('GET ${a.url} → ${res.statusCode}');
        }

        final length = res.contentLength;
        var received = 0;
        var lastTick = -1;
        var stopped = false;
        final sink = target.openWrite();
        try {
          await for (final chunk in _untilCancelled(res.stream, cancelled,
              onCancelled: () => stopped = true)) {
            sink.add(chunk);
            received += chunk.length;
            final soFar = finished + received;
            // One tick per percent (or per 4 MB when the size is unknown).
            final mark = total != null && total > 0
                ? soFar * 100 ~/ total
                : soFar ~/ (4 * 1024 * 1024);
            if (mark != lastTick) {
              lastTick = mark;
              yield DownloadProgress(
                  phase: DownloadPhase.downloading,
                  received: soFar,
                  total: total);
            }
          }
        } finally {
          await sink.close();
        }
        if (stopped) return; // cancelled: the outer finally removes the partial
        if (length != null && length > 0 && received != length) {
          throw StateError('the download of ${a.destName} was cut short '
              '($received of $length bytes) — try again');
        }
        finished += received;
        if (!isArchive) {
          target.renameSync(dest.path);
          leftovers.remove(target);
        }
      }

      if (isArchive) {
        yield DownloadProgress(
            phase: DownloadPhase.extracting, received: finished, total: total);
        await _unpack(entry, dir, File(p.join(dir, artifacts.single.destName)));
      }

      yield const DownloadProgress(phase: DownloadPhase.placing);
      await _afterInstall(id, dir);

      if (!await _probe.isInstalled(id)) {
        throw StateError('the download of ${entry.spec.title} is incomplete: '
            'it is not where the app looks for it ($dir)');
      }
      yield const DownloadProgress(phase: DownloadPhase.done);
    } finally {
      client.close();
      for (final f in leftovers) {
        if (f.existsSync()) f.deleteSync();
      }
    }
  }

  /// [body] until [cancelled] completes, then done (and [body] cancelled), so
  /// an `await for` over it ends even while no chunk is arriving.
  static Stream<List<int>> _untilCancelled(
      Stream<List<int>> body, Future<void> cancelled,
      {required void Function() onCancelled}) {
    StreamSubscription<List<int>>? sub;
    late final StreamController<List<int>> c;
    c = StreamController<List<int>>(
      onListen: () {
        sub = body.listen(c.add, onError: c.addError, onDone: c.close);
        cancelled.then((_) {
          if (c.isClosed) return;
          onCancelled();
          sub?.cancel();
          c.close();
        });
      },
      onPause: () => sub?.pause(),
      onResume: () => sub?.resume(),
      onCancel: () => sub?.cancel(),
    );
    return c.stream;
  }

  /// Unpacks [archive] into [dir], and lifts the contents of a lone wrapper
  /// folder (the release archives hold one top-level folder) up into [dir].
  Future<void> _unpack(ManifestEntry entry, String dir, File archive) async {
    // Into a scratch folder first, so a wrapper (or half-unpacked leftovers of an
    // earlier attempt) can never be mistaken for the install itself.
    final scratch = Directory(p.join(dir, '.unpack'));
    if (scratch.existsSync()) scratch.deleteSync(recursive: true);
    scratch.createSync();
    try {
      final extract =
          entry.kind == InstallKind.unzip ? _extractZip : _extractTar;
      await extract(archive.path, scratch.path);

      var top = scratch.listSync();
      if (top.length == 1 && top.single is Directory) {
        top = (top.single as Directory).listSync(); // lift out of the wrapper
      }
      for (final e in top) {
        final dest = p.join(dir, p.basename(e.path));
        final type = FileSystemEntity.typeSync(dest);
        if (type == FileSystemEntityType.directory) {
          Directory(dest).deleteSync(recursive: true);
        } else if (type != FileSystemEntityType.notFound) {
          File(dest).deleteSync();
        }
        e.renameSync(dest);
      }
    } finally {
      if (scratch.existsSync()) scratch.deleteSync(recursive: true);
    }
  }

  /// Steps some pieces need once their files are down.
  Future<void> _afterInstall(DependencyId id, String dir) async {
    if (id == DependencyId.sherpaTransducer) {
      // The hotword-biased decoder wants a vocab derived from `bpe.model`;
      // without it the model still runs, just unbiased.
      final model = File(p.join(dir, 'bpe.model'));
      if (model.existsSync()) {
        File(p.join(dir, 'bpe.vocab'))
            .writeAsStringSync(bpeVocabFromModel(model.readAsBytesSync()));
      }
    }
  }
}
