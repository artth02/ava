/// Joins a build folder's two halves into the single `universe.sqlite` and
/// `corpus.json`: what the installer bundles and the app's "Check for
/// updates" downloads until the app fetches the halves itself (phase 4 of
/// `docs/corpus-auto-update-plan.md`).
///
///   dart run tool/lore/combine_corpus.dart [--dir build/corpus]
library;

import 'dart:io';

import 'package:ava/game/data/lore/ingest/corpus_writer.dart';

Future<void> main(List<String> args) async {
  final i = args.indexOf('--dir');
  final dir = i < 0 ? 'build/corpus' : args[i + 1];
  final manifest = await combineCorpusParts(dir);
  stderr.writeln('[combine_corpus] wrote $dir/universe.sqlite (${manifest.bytes} bytes)');
}
