/// Builds the online half without the embedding model: prices and mining
/// spots change daily, the articles don't, so their embeddings carry over
/// from the last build. Plain Dart, so it runs anywhere (a Linux CI runner).
///
///   dart run tool/lore/build_online_db.dart [--dir build/corpus]
///
/// Reads `normalized-online.json`, writes `online.sqlite` and `online.json`.
/// Exits 3 when a text is new or changed: that build needs the model
/// (`build_universe_db.dart`), and `refresh_corpus.ps1` then runs it.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/game/data/lore/ingest/corpus_writer.dart';

Future<void> main(List<String> args) async {
  final i = args.indexOf('--dir');
  final dir = i < 0 ? 'build/corpus' : args[i + 1];
  final json = jsonDecode(File('$dir/normalized-online.json').readAsStringSync()) as Map<String, dynamic>;
  try {
    await writeCorpusPart(json, outDir: dir, log: (s) => stderr.writeln('[build_online_db] $s'));
  } on NeedsEmbeddingModel catch (e) {
    stderr.writeln('[build_online_db] $e');
    exitCode = 3;
  }
}
