import 'package:ava/core/setup/artifact_manifest.dart';
import 'package:ava/core/setup/dependency.dart';
import 'package:ava/game/data/intent/ollama_intent_parser.dart';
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

  test('ollamaPull entry has no artifacts; archive entries have exactly one', () {
    for (final entry in kManifest.values) {
      final win = entry.artifactsFor(TargetOs.windows);
      switch (entry.kind) {
        case InstallKind.ollamaPull:
          expect(entry.artifactsFor(TargetOs.macos), isEmpty);
          expect(win, isEmpty);
        case InstallKind.unzip:
        case InstallKind.untarGz:
          if (entry.platforms.contains(TargetOs.windows)) {
            expect(win.length, 1, reason: entry.spec.id.name);
          }
        case InstallKind.looseFiles:
          expect(win, isNotEmpty, reason: entry.spec.id.name);
      }
    }
  });

  test('unsupported platform yields no artifacts', () {
    // whisper.cpp binaries are Windows-only in the manifest.
    final whisper = kManifest[DependencyId.whisperBinary]!;
    expect(whisper.artifactsFor(TargetOs.linux), isEmpty);
    expect(whisper.artifactsFor(TargetOs.macos), isEmpty);
    expect(whisper.artifactsFor(TargetOs.windows), isNotEmpty);
  });

  test('Ollama model id matches OllamaIntentParser default (no drift)', () {
    final parser = OllamaIntentParser(systemPrompt: 'x');
    addTearDown(parser.dispose);
    expect(
      kManifest[DependencyId.ollamaModel]!.spec.title,
      contains(parser.model),
    );
  });
}
