import 'package:ava/core/llm/llama_paths.dart';
import 'package:ava/core/setup/artifact_manifest.dart';
import 'package:ava/core/setup/dependency.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every DependencyId has a manifest entry with a matching spec', () {
    for (final id in DependencyId.values) {
      final entry = kManifest[id];
      expect(entry, isNotNull, reason: id.name);
      expect(entry!.spec.id, id, reason: id.name);
      expect(entry.spec.title.trim(), isNotEmpty, reason: id.name);
    }
  });

  test('download artifacts: https only, from an allow-listed host', () {
    const hosts = {
      'huggingface.co',
      'github.com',
    };
    for (final entry in kManifest.values) {
      for (final os in TargetOs.values) {
        for (final a in entry.artifactsFor(os)) {
          final u = Uri.parse(a.url);
          expect(u.scheme, 'https', reason: a.url);
          expect(hosts.contains(u.host), isTrue, reason: a.url);
          expect(a.destName, isNotEmpty, reason: a.url);
        }
      }
    }
  });

  test('archive entries have exactly one artifact on Windows', () {
    for (final entry in kManifest.values) {
      final win = entry.artifactsFor(TargetOs.windows);
      switch (entry.kind) {
        case InstallKind.unzip:
        case InstallKind.untarGz:
        case InstallKind.untarBz2:
          if (entry.platforms.contains(TargetOs.windows)) {
            expect(win.length, 1, reason: entry.spec.id.name);
          }
        case InstallKind.looseFiles:
          expect(win, isNotEmpty, reason: entry.spec.id.name);
      }
    }
  });

  test('where every size is pinned the advertised download size adds up', () {
    // The size shown next to a download button must be what will be fetched.
    var checked = 0;
    for (final entry in kManifest.values) {
      final artifacts = entry.artifactsFor(TargetOs.windows);
      if (artifacts.isEmpty || artifacts.any((a) => a.sizeBytes == 0)) continue;
      checked++;
      expect(entry.spec.downloadBytes,
          artifacts.fold<int>(0, (sum, a) => sum + a.sizeBytes),
          reason: entry.spec.id.name);
    }
    expect(checked, greaterThanOrEqualTo(6)); // the models the UI offers
  });

  test('the files of a folder-installed model are listed with the tokens last',
      () {
    // A folder only counts as installed once tokens.txt exists, so an
    // interrupted download must not leave it behind the weights it belongs to.
    for (final id in [DependencyId.sherpaMoonshine, DependencyId.sherpaTransducer]) {
      final files = kManifest[id]!
          .artifactsFor(TargetOs.windows)
          .where((a) => !a.optional)
          .map((a) => a.destName)
          .toList();
      expect(files.last, 'tokens.txt', reason: id.name);
    }
  });

  test('unsupported platform yields no artifacts', () {
    // whisper.cpp binaries are Windows-only in the manifest.
    final whisper = kManifest[DependencyId.whisperBinary]!;
    expect(whisper.artifactsFor(TargetOs.linux), isEmpty);
    expect(whisper.artifactsFor(TargetOs.macos), isEmpty);
    expect(whisper.artifactsFor(TargetOs.windows), isNotEmpty);
  });

  test('llama.cpp is Windows-only (lore generation, not intent parsing)', () {
    final llama = kManifest[DependencyId.llamaBinary]!;
    expect(llama.platforms, {TargetOs.windows});
    expect(llama.artifactsFor(TargetOs.windows), hasLength(1));
    expect(llama.spec.title, contains('Lore'));
  });

  test('the quality lore model has a pinned size and sha256', () {
    final quality =
        kManifest[DependencyId.loreModelQuality]!.artifactsFor(TargetOs.windows).single;
    expect(quality.sizeBytes, 1107409472);
    expect(quality.sha256, hasLength(64));
    expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(quality.sha256!), isTrue);
  });

  test('the fast lore model file name matches LoreModel.fast', () {
    final fast =
        kManifest[DependencyId.loreModelFast]!.artifactsFor(TargetOs.windows).single;
    expect(fast.destName, LoreModel.fast.fileName);
  });

  test('the quality lore model file name matches LoreModel.quality', () {
    final quality =
        kManifest[DependencyId.loreModelQuality]!.artifactsFor(TargetOs.windows).single;
    expect(quality.destName, LoreModel.quality.fileName);
  });

  test('the llama.cpp release tag looks like a real weekly tag', () {
    expect(RegExp(r'^b\d{4,5}$').hasMatch(kLlamaCppTag), isTrue);
  });
}
