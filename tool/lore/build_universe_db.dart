/// Stage 2 of the game database build: embeds the text of one half and
/// writes it. A Flutter entrypoint, not `dart run`, because
/// `flutter_onnxruntime` only works inside a running Flutter engine; the
/// writing itself is `corpus_writer.dart`, shared with the model-free
/// `build_online_db.dart`.
///
///   powershell -ExecutionPolicy Bypass -File tool/lore/refresh_corpus.ps1   # the usual way
///   flutter run -d windows --profile -t tool/lore/build_universe_db.dart \
///     --dart-define=AVA_LORE_IN=build/corpus/normalized-game.json \
///     --dart-define=AVA_CORPUS_OUT=build/corpus \
///     --dart-define=AVA_MODEL_ROOT=path/to/folder-holding-embedding
///
/// - `AVA_LORE_IN`: what stage 1 wrote; it says which half it is.
/// - `AVA_CORPUS_OUT`: the build folder. The file already there is kept as
///   `.previous`, and text that didn't change keeps its embedding.
/// - `AVA_MODEL_ROOT`: a folder holding `embedding/`. Unset: the app's data
///   folder, where Voice settings installs it.
///
/// `--profile` builds into `build/windows/x64/runner/Profile`, so the builder
/// never overwrites your Release `ava.exe`. See `docs/lore-corpus-sources.md`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ava/core/ml/text_embedder.dart';
import 'package:ava/game/data/lore/ingest/corpus_writer.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _BuilderApp());
}

class _BuilderApp extends StatefulWidget {
  const _BuilderApp();

  @override
  State<_BuilderApp> createState() => _BuilderAppState();
}

class _BuilderAppState extends State<_BuilderApp> {
  String _status = 'starting...';

  @override
  void initState() {
    super.initState();
    _run();
  }

  void _log(String message) {
    stderr.writeln('[build_universe_db] $message');
    if (mounted) setState(() => _status = message);
  }

  Future<void> _run() async {
    try {
      await _build(_log);
      _log('done — exiting');
      exit(0);
    } catch (e, st) {
      stderr.writeln('[build_universe_db] FAILED: $e\n$st');
      exit(1);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: const Color(0xFF0B0E14),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _status,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Color(0xFFE7ECF4),
                    fontSize: 15,
                    fontFamily: 'monospace'),
              ),
            ),
          ),
        ),
      );
}

/// A hash of the files the embedder reads (weights and vocabulary, by
/// content, not name): embeddings are only reused from a build made with the
/// very same model. Nothing else in the folder counts: the app keeps its own
/// command-anchor cache there.
String _modelHash(String modelRoot) {
  final files = OnnxTextEmbedder.modelFiles(modelRoot)!;
  final parts = [for (final f in [files.model, files.vocab]) '${sha256.convert(f.readAsBytesSync())}'];
  return sha256.convert(utf8.encode(parts.join('|'))).toString();
}

Future<void> _build(void Function(String) log) async {
  const inPath = String.fromEnvironment('AVA_LORE_IN');
  const outDir = String.fromEnvironment('AVA_CORPUS_OUT');
  const modelArg = String.fromEnvironment('AVA_MODEL_ROOT');
  if (inPath.isEmpty || outDir.isEmpty) throw StateError('AVA_LORE_IN and AVA_CORPUS_OUT are required');
  final inFile = File(inPath);
  if (!inFile.existsSync()) throw StateError('$inPath not found: run fetch_sources.dart first');

  final modelRoot = modelArg.isEmpty ? (await getApplicationSupportDirectory()).path : modelArg;
  if (!OnnxTextEmbedder.isInstalled(modelRoot)) {
    throw StateError('No embedding model at ${OnnxTextEmbedder.modelDir(modelRoot)}: '
        '${modelArg.isEmpty ? 'run the app once and download it from Voice settings first' : 'AVA_MODEL_ROOT must hold an embedding/ folder'}.');
  }
  if (TextEmbedder.dimensions != kEmbeddingDimensions) {
    throw StateError('the app embeds ${TextEmbedder.dimensions} dimensions, the corpus holds $kEmbeddingDimensions');
  }

  log('reading $inPath...');
  final json = jsonDecode(inFile.readAsStringSync()) as Map<String, dynamic>;
  log('loading embedding model...');
  final embedder = await OnnxTextEmbedder.load(modelRoot);
  try {
    await writeCorpusPart(
      json,
      outDir: outDir,
      modelHash: _modelHash(modelRoot),
      embed: (texts) async => [for (final v in await embedder.embedBatch(texts)) v.buffer.asUint8List()],
      log: log,
    );
  } finally {
    await embedder.dispose();
  }
}
