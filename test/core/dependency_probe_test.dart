import 'dart:io';

import 'package:ava/core/audio/stt_model.dart';
import 'package:ava/core/setup/artifact_manifest.dart';
import 'package:ava/core/setup/dependency.dart';
import 'package:ava/core/setup/dependency_probe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../support/fake_dependencies.dart';

void main() {
  late Directory root;
  late DiskDependencyProbe probe;

  File touch(String rel) =>
      File(p.join(root.path, rel))..createSync(recursive: true);

  setUp(() {
    root = Directory.systemTemp.createTempSync('ava_probe_');
    addTearDown(() => root.deleteSync(recursive: true));
    probe = DiskDependencyProbe(
      appSupportDir: () async => root.path,
      whisperModelDirs: [p.join(root.path, 'models')],
      whisperBinaryDirs: [p.join(root.path, 'bin', 'whisper')],
      sherpaDirs: [p.join(root.path, 'sherpa')],
    );
  });

  group('whisper models', () {
    test('each size is found by its own file', () async {
      expect(await probe.isInstalled(DependencyId.whisperModelStandard), isFalse);
      touch('models/ggml-base.en.bin');
      expect(await probe.isInstalled(DependencyId.whisperModelStandard), isTrue);
    });

    test('another size does not stand in for the one asked about', () async {
      touch('models/ggml-tiny.en.bin');
      expect(await probe.isInstalled(DependencyId.whisperModelFast), isTrue);
      expect(await probe.isInstalled(DependencyId.whisperModelStandard), isFalse);
      expect(await probe.isInstalled(DependencyId.whisperModelAccurate), isFalse);
    });
  });

  group('the whisper.cpp program', () {
    test('is found in the folder the app unpacks it to', () async {
      expect(await probe.isInstalled(DependencyId.whisperBinary), isFalse);
      touch('bin/whisper/whisper-server${Platform.isWindows ? '.exe' : ''}');
      expect(await probe.isInstalled(DependencyId.whisperBinary), isTrue);
    });

    test('is found when the release zip wrapped it in a folder', () async {
      touch('bin/whisper/Release/whisper-server${Platform.isWindows ? '.exe' : ''}');
      expect(await probe.isInstalled(DependencyId.whisperBinary), isTrue);
    });
  });

  test('a sherpa model counts once its folder holds tokens.txt', () async {
    expect(await probe.isInstalled(DependencyId.sherpaMoonshine), isFalse);
    touch('sherpa/moonshine/encode.int8.onnx');
    expect(await probe.isInstalled(DependencyId.sherpaMoonshine), isFalse);
    touch('sherpa/moonshine/tokens.txt');
    expect(await probe.isInstalled(DependencyId.sherpaMoonshine), isTrue);
    expect(await probe.isInstalled(DependencyId.sherpaTransducer), isFalse,
        reason: 'a different model, a different folder');
  });

  test('Kokoro counts once the whole pack is unpacked', () async {
    expect(await probe.isInstalled(DependencyId.kokoroVoices), isFalse);
    for (final f in ['model.onnx', 'voices.bin', 'tokens.txt']) {
      touch('kokoro/$f');
    }
    expect(await probe.isInstalled(DependencyId.kokoroVoices), isFalse,
        reason: 'no espeak-ng-data yet');
    Directory(p.join(root.path, 'kokoro', 'espeak-ng-data')).createSync();
    expect(await probe.isInstalled(DependencyId.kokoroVoices), isTrue);
  });

  test('the embedding model counts the way the embedder looks for it', () async {
    expect(await probe.isInstalled(DependencyId.embeddingModel), isFalse);
    touch('embedding/model_quantized.onnx');
    expect(await probe.isInstalled(DependencyId.embeddingModel), isFalse, reason: 'no vocabulary yet');
    touch('embedding/vocab.txt');
    expect(await probe.isInstalled(DependencyId.embeddingModel), isTrue);
  });

  test('an older install\'s model.onnx still counts', () async {
    touch('embedding/model.onnx');
    touch('embedding/vocab.txt');
    expect(await probe.isInstalled(DependencyId.embeddingModel), isTrue);
  });

  test('what the download writes is what the embedder reads (they once disagreed)', () {
    final names = [for (final a in kManifest[DependencyId.embeddingModel]!.artifactsFor(TargetOs.windows)) a.destName];
    expect(names, contains('model_quantized.onnx'));
    expect(names, contains('vocab.txt'));
  });

  group('missingFor', () {
    test('a whisper model with no program brings the program first (Windows)',
        () async {
      final missing = await missingFor(
          DependencyId.whisperModelStandard, FakeDependencyProbe(),
          os: TargetOs.windows);
      expect(missing,
          [DependencyId.whisperBinary, DependencyId.whisperModelStandard]);
    });

    test('with the program already there only the model is fetched', () async {
      final missing = await missingFor(DependencyId.whisperModelFast,
          FakeDependencyProbe({DependencyId.whisperBinary}),
          os: TargetOs.windows);
      expect(missing, [DependencyId.whisperModelFast]);
    });

    test('where the manifest has no program download, only the model is asked for',
        () async {
      final missing = await missingFor(
          DependencyId.whisperModelFast, FakeDependencyProbe(),
          os: TargetOs.macos);
      expect(missing, [DependencyId.whisperModelFast]);
    });

    test('everything present means nothing to download', () async {
      final missing = await missingFor(
          DependencyId.whisperModelStandard,
          FakeDependencyProbe({
            DependencyId.whisperBinary,
            DependencyId.whisperModelStandard,
          }),
          os: TargetOs.windows);
      expect(missing, isEmpty);
    });

    test('a sherpa model and Kokoro need only themselves', () async {
      final none = FakeDependencyProbe();
      expect(await missingFor(DependencyId.sherpaMoonshine, none),
          [DependencyId.sherpaMoonshine]);
      expect(await missingFor(DependencyId.kokoroVoices, none),
          [DependencyId.kokoroVoices]);
      expect(
          await missingFor(DependencyId.kokoroVoices,
              FakeDependencyProbe({DependencyId.kokoroVoices})),
          isEmpty);
    });
  });

  test('every speech model maps to its download', () {
    expect({for (final m in SttModel.values) sttDependency(m)},
        hasLength(SttModel.values.length));
    expect(sttDependency(SttModel.sherpaTransducer),
        DependencyId.sherpaTransducer);
    expect(sttDependency(SttModel.whisperAccurate),
        DependencyId.whisperModelAccurate);
  });
}
