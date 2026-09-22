import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:ava/core/setup/artifact_manifest.dart';
import 'package:ava/core/setup/dependency.dart';
import 'package:ava/core/setup/dependency_installer.dart';
import 'package:ava/core/setup/dependency_probe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// A client that answers by URL; remembers what it was asked for.
class _FakeClient extends http.BaseClient {
  _FakeClient(this.respond);

  final Future<http.StreamedResponse> Function(Uri url) respond;
  final asked = <Uri>[];
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    asked.add(request.url);
    return respond(request.url);
  }

  @override
  void close() => closed = true;
}

http.StreamedResponse _ok(List<int> bytes, {int? length, int chunk = 25}) {
  final parts = <List<int>>[
    for (var i = 0; i < bytes.length; i += chunk)
      bytes.sublist(i, i + chunk > bytes.length ? bytes.length : i + chunk),
  ];
  return http.StreamedResponse(Stream.fromIterable(parts), 200,
      contentLength: length ?? bytes.length);
}

http.StreamedResponse _status(int code) =>
    http.StreamedResponse(const Stream.empty(), code);

/// What unpacking the Kokoro archive produces: one wrapper folder with the model.
Future<void> _unpackKokoro(String archive, String into) async {
  final pack = Directory(p.join(into, kKokoroPackName))..createSync();
  for (final f in ['model.onnx', 'voices.bin', 'tokens.txt']) {
    File(p.join(pack.path, f)).writeAsStringSync('x');
  }
  Directory(p.join(pack.path, 'espeak-ng-data')).createSync();
}

void main() {
  late Directory root;
  late DiskDependencyProbe probe;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ava_installer_');
    addTearDown(() => root.deleteSync(recursive: true));
    probe = DiskDependencyProbe(
      appSupportDir: () async => root.path,
      whisperModelDirs: [p.join(root.path, 'models')],
      whisperBinaryDirs: [p.join(root.path, 'bin', 'whisper')],
      sherpaDirs: [p.join(root.path, 'sherpa')],
    );
  });

  DependencyInstaller installer(_FakeClient client,
          {ExtractArchive? tar, TargetOs os = TargetOs.windows}) =>
      HttpDependencyInstaller(
        rootDir: () async => root.path,
        probe: probe,
        clientFactory: () => client,
        extractTar: tar ?? _unpackKokoro,
        os: os,
      );

  Future<List<DownloadProgress>> run(DependencyInstaller i, DependencyId id) =>
      i.install(id).toList();

  bool leftovers(String dir) => Directory(dir).existsSync() &&
      Directory(dir).listSync(recursive: true).any((e) =>
          e.path.endsWith('.part') ||
          e.path.endsWith('.tar.bz2') ||
          e.path.endsWith('.zip') ||
          p.basename(e.path) == '.unpack');

  group('a single archive (Kokoro, .tar.bz2)', () {
    test('downloads, unpacks and lays the model out flat in its folder',
        () async {
      final client = _FakeClient((_) async => _ok(List.filled(100, 7)));
      final ticks = await run(installer(client), DependencyId.kokoroVoices);

      final phases = ticks.map((t) => t.phase).toList();
      expect(phases.first, DownloadPhase.connecting);
      expect(phases.last, DownloadPhase.done);
      expect(phases.indexOf(DownloadPhase.extracting),
          greaterThan(phases.lastIndexOf(DownloadPhase.downloading)));
      expect(phases.contains(DownloadPhase.placing), isTrue);

      expect(await probe.isInstalled(DependencyId.kokoroVoices), isTrue);
      expect(File(p.join(root.path, 'kokoro', 'model.onnx')).existsSync(), isTrue,
          reason: 'lifted out of the archive\'s wrapper folder');
      expect(Directory(p.join(root.path, 'kokoro', kKokoroPackName)).existsSync(),
          isFalse);
      expect(leftovers(p.join(root.path, 'kokoro')), isFalse);
      expect(client.closed, isTrue);
      expect(client.asked.single.toString(), kKokoroPackUrl);
    });

    test('progress is a share of the pinned size', () async {
      final client = _FakeClient((_) async => _ok(List.filled(100, 7)));
      final ticks = await run(installer(client), DependencyId.kokoroVoices);
      final down =
          ticks.where((t) => t.phase == DownloadPhase.downloading).toList();
      expect(down.first.total, 349906910);
      // A tick per percent of the *pinned* total: 100 bytes of 334 MB stay at
      // 0 %, so only the first chunk reports.
      expect(down.first.received, 25);
      expect(down.first.fraction, lessThan(0.001));
    });

    test('an unpacked pack with files missing is refused as incomplete',
        () async {
      final client = _FakeClient((_) async => _ok(List.filled(100, 7)));
      await expectLater(
        run(
            installer(client, tar: (archive, into) async {
              final pack = Directory(p.join(into, kKokoroPackName))..createSync();
              File(p.join(pack.path, 'tokens.txt')).writeAsStringSync('x');
            }),
            DependencyId.kokoroVoices),
        throwsA(isA<StateError>()
            .having((e) => e.message, 'message', contains('incomplete'))),
      );
      expect(await probe.isInstalled(DependencyId.kokoroVoices), isFalse);
    });

    test('an unpacking failure is reported and the archive is removed',
        () async {
      final client = _FakeClient((_) async => _ok(List.filled(100, 7)));
      await expectLater(
        run(installer(client,
                tar: (a, d) async => throw StateError('unpacking failed (tar exit 1)')),
            DependencyId.kokoroVoices),
        throwsA(isA<StateError>()
            .having((e) => e.message, 'message', contains('tar exit 1'))),
      );
      expect(leftovers(p.join(root.path, 'kokoro')), isFalse);
    });

    test('a stale wrapper folder from an earlier attempt does not confuse a retry',
        () async {
      final stale = Directory(p.join(root.path, 'kokoro', kKokoroPackName))
        ..createSync(recursive: true);
      File(p.join(stale.path, 'junk.bin')).writeAsStringSync('old');

      final client = _FakeClient((_) async => _ok(List.filled(100, 7)));
      await run(installer(client), DependencyId.kokoroVoices);

      expect(await probe.isInstalled(DependencyId.kokoroVoices), isTrue);
      expect(File(p.join(root.path, 'kokoro', 'junk.bin')).existsSync(), isFalse);
    });
  });

  group('failures', () {
    test('a non-200 answer names the status and leaves nothing behind',
        () async {
      final client = _FakeClient((_) async => _status(404));
      await expectLater(
        run(installer(client), DependencyId.kokoroVoices),
        throwsA(isA<HttpException>()
            .having((e) => e.message, 'message', contains('404'))),
      );
      expect(leftovers(p.join(root.path, 'kokoro')), isFalse);
      expect(client.closed, isTrue);
    });

    test('a download cut short is refused, not unpacked', () async {
      var unpacked = false;
      final client =
          _FakeClient((_) async => _ok(List.filled(100, 7), length: 500));
      await expectLater(
        run(installer(client, tar: (a, d) async => unpacked = true),
            DependencyId.kokoroVoices),
        throwsA(isA<StateError>()
            .having((e) => e.message, 'message', contains('cut short'))),
      );
      expect(unpacked, isFalse);
      expect(leftovers(p.join(root.path, 'kokoro')), isFalse);
    });

    test('cancelling mid-download stops it and removes the partial file',
        () async {
      final body = StreamController<List<int>>();
      final client = _FakeClient((_) async =>
          http.StreamedResponse(body.stream, 200, contentLength: 100));

      final first = Completer<void>();
      final sub = installer(client).install(DependencyId.kokoroVoices).listen((t) {
        if (t.phase == DownloadPhase.downloading && !first.isCompleted) {
          first.complete();
        }
      });
      body.add(List.filled(25, 7));
      await first.future;
      // The file is created by the (asynchronous) write; give it a moment.
      final archive =
          File(p.join(root.path, 'kokoro', '$kKokoroPackName.tar.bz2'));
      for (var i = 0; i < 100 && !archive.existsSync(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(archive.existsSync(), isTrue,
          reason: 'the archive is being written');

      // cancel() can't interrupt the generator mid-`await` on the next chunk (it
      // is a suspension point Dart cancellation doesn't preempt); the generator
      // only unwinds — closing the client, deleting the partial file — once that
      // await settles, which body.close() does. Both are therefore async from
      // here, so poll instead of asserting the instant after.
      await sub.cancel();
      await body.close();
      final kokoroDir = p.join(root.path, 'kokoro');
      for (var i = 0; i < 100 && leftovers(kokoroDir); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      expect(leftovers(kokoroDir), isFalse);
      expect(client.closed, isTrue);
      expect(await probe.isInstalled(DependencyId.kokoroVoices), isFalse);
    });

    test('a piece with no download for this system says so', () async {
      final client = _FakeClient((_) async => fail('no request expected'));
      await expectLater(
        run(installer(client, os: TargetOs.linux), DependencyId.whisperBinary),
        throwsA(isA<StateError>()
            .having((e) => e.message, 'message', contains('automatically'))),
      );
      expect(client.asked, isEmpty);
    });
  });

  group('loose files (a sherpa model)', () {
    // The manifest's real URLs; each answered with a few bytes.
    Future<http.StreamedResponse> serve(Uri url) async =>
        _ok(utf8.encode('bytes of ${p.basename(url.path)}'));

    test('every file lands in the model folder, tokens last', () async {
      final client = _FakeClient(serve);
      final ticks = await run(installer(client), DependencyId.sherpaMoonshine);

      expect(ticks.last.phase, DownloadPhase.done);
      final dir = p.join(root.path, 'sherpa', 'moonshine');
      expect(Directory(dir).listSync().map((e) => p.basename(e.path)).toSet(), {
        'preprocess.onnx',
        'encode.int8.onnx',
        'uncached_decode.int8.onnx',
        'cached_decode.int8.onnx',
        'tokens.txt',
      });
      expect(client.asked.last.path, endsWith('tokens.txt'));
      expect(leftovers(dir), isFalse);
      expect(await probe.isInstalled(DependencyId.sherpaMoonshine), isTrue);
    });

    test('progress runs across all the files, not one at a time', () async {
      final client = _FakeClient(serve);
      final ticks = await run(installer(client), DependencyId.sherpaMoonshine);
      final down =
          ticks.where((t) => t.phase == DownloadPhase.downloading).toList();
      expect(down.every((t) => t.total == 123967539), isTrue,
          reason: 'one total for the whole model');
      // Later files continue from where the earlier ones ended.
      for (var i = 1; i < down.length; i++) {
        expect(down[i].received, greaterThanOrEqualTo(down[i - 1].received));
      }
    });

    test('a retry keeps the files an earlier attempt finished', () async {
      final dir = p.join(root.path, 'sherpa', 'moonshine');
      Directory(dir).createSync(recursive: true);
      // tokens.txt is pinned at 436688 bytes: an exact-size copy is "finished".
      File(p.join(dir, 'tokens.txt')).writeAsBytesSync(Uint8List(436688));

      final client = _FakeClient(serve);
      await run(installer(client), DependencyId.sherpaMoonshine);

      expect(client.asked.where((u) => u.path.endsWith('tokens.txt')), isEmpty,
          reason: 'not downloaded again');
      expect(client.asked, hasLength(4));
    });

    test('a half-written file of an earlier attempt is fetched again',
        () async {
      final dir = p.join(root.path, 'sherpa', 'moonshine');
      Directory(dir).createSync(recursive: true);
      File(p.join(dir, 'preprocess.onnx')).writeAsBytesSync(Uint8List(10));

      final client = _FakeClient(serve);
      await run(installer(client), DependencyId.sherpaMoonshine);

      expect(client.asked.any((u) => u.path.endsWith('preprocess.onnx')), isTrue);
      expect(File(p.join(dir, 'preprocess.onnx')).lengthSync(),
          isNot(10)); // replaced by the fresh download
    });

    test('a failure part-way keeps what is finished and removes the partial',
        () async {
      final client = _FakeClient((url) async => url.path.contains('cached_decode')
          ? _status(500)
          : serve(url));
      await expectLater(run(installer(client), DependencyId.sherpaMoonshine),
          throwsA(isA<HttpException>()));

      final dir = p.join(root.path, 'sherpa', 'moonshine');
      expect(File(p.join(dir, 'preprocess.onnx')).existsSync(), isTrue);
      expect(leftovers(dir), isFalse);
      expect(await probe.isInstalled(DependencyId.sherpaMoonshine), isFalse,
          reason: 'tokens.txt was never reached');
    });
  });

  group('the Zipformer model', () {
    /// A minimal sentencepiece `ModelProto`: two pieces, each as field 1 holding
    /// `piece` (field 1, string) and `score` (field 2, float).
    Uint8List bpeModel() {
      List<int> piece(String text, double score) {
        final s = utf8.encode(text);
        final f = ByteData(4)..setFloat32(0, score, Endian.little);
        final body = [0x0a, s.length, ...s, 0x15, ...f.buffer.asUint8List()];
        return [0x0a, body.length, ...body];
      }

      return Uint8List.fromList([...piece('<unk>', 0), ...piece('▁the', -1.5)]);
    }

    test('derives bpe.vocab from bpe.model after the download', () async {
      final client = _FakeClient((url) async => url.path.endsWith('bpe.model')
          ? _ok(bpeModel())
          : _ok(utf8.encode('x')));
      await run(installer(client), DependencyId.sherpaTransducer);

      final vocab = File(p.join(root.path, 'sherpa', 'transducer', 'bpe.vocab'));
      expect(vocab.existsSync(), isTrue);
      expect(vocab.readAsLinesSync(), ['<unk> 0.0', '▁the -1.5']);
    });

    test('bpe.model is optional: a 404 for it still installs the model',
        () async {
      final client = _FakeClient((url) async =>
          url.path.endsWith('bpe.model') ? _status(404) : _ok(utf8.encode('x')));
      final ticks = await run(installer(client), DependencyId.sherpaTransducer);

      expect(ticks.last.phase, DownloadPhase.done);
      expect(File(p.join(root.path, 'sherpa', 'transducer', 'bpe.vocab')).existsSync(),
          isFalse);
      expect(await probe.isInstalled(DependencyId.sherpaTransducer), isTrue);
    });
  });

  group('the whisper.cpp program (.zip)', () {
    Uint8List zipOf(Map<String, String> files) {
      final archive = Archive();
      files.forEach((name, body) =>
          archive.addFile(ArchiveFile.bytes(name, utf8.encode(body))));
      return Uint8List.fromList(ZipEncoder().encode(archive));
    }

    final server = 'whisper-server${Platform.isWindows ? '.exe' : ''}';

    DependencyInstaller realZip(_FakeClient c) => HttpDependencyInstaller(
          rootDir: () async => root.path,
          probe: probe,
          clientFactory: () => c,
          os: TargetOs.windows,
          // default extractors: the real zip decoder is what is under test
        );

    test('unpacks a flat zip into its folder and finds the program', () async {
      final zip = zipOf({server: 'exe', 'whisper-cli': 'exe', 'x.dll': 'dll'});
      final client = _FakeClient((_) async => _ok(zip));

      await run(realZip(client), DependencyId.whisperBinary);
      final dir = p.join(root.path, 'bin', 'whisper');
      expect(File(p.join(dir, server)).existsSync(), isTrue);
      expect(File(p.join(dir, 'x.dll')).existsSync(), isTrue);
      expect(await probe.isInstalled(DependencyId.whisperBinary), isTrue);
      expect(leftovers(dir), isFalse);
    });

    test('lifts the files out of a wrapper folder', () async {
      final zip = zipOf({'Release/$server': 'exe', 'Release/x.dll': 'dll'});
      final client = _FakeClient((_) async => _ok(zip));

      await run(realZip(client), DependencyId.whisperBinary);
      final dir = p.join(root.path, 'bin', 'whisper');
      expect(File(p.join(dir, server)).existsSync(), isTrue);
      expect(Directory(p.join(dir, 'Release')).existsSync(), isFalse);
    });
  });
}

