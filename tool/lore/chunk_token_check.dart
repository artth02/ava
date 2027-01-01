/// How much of each corpus chunk the embedder can see. The sentence model reads
/// at most 128 word pieces ([kEmbedderTokens], `WordPieceTokenizer.encode`'s
/// default, what `OnnxTextEmbedder` uses), counting [CLS] and [SEP]; the rest of
/// a longer text is cut without a word, so its vector describes only the start.
///
///   dart run tool/lore/chunk_token_check.dart [build-folder] [vocab.txt]
///
/// Defaults: `build/corpus` and `<app-support>/embedding/vocab.txt`
/// (`%APPDATA%\com.ava\ava`). Reads every `lore_chunks` row of the halves it
/// finds (`game-*.sqlite`, `online.sqlite`), tokenizes exactly what the build
/// embeds (`"title\n\nbody"`, `embeddingKey`) and writes `reports/chunk_tokens.txt`:
/// per kind, how many chunks go past the window, how far (median, p95, worst),
/// and the share of the text the embedder never sees. Read-only; no embedding
/// model needed, only the vocabulary file.
library;

import 'dart:io';

import 'package:ava/core/ml/wordpiece_tokenizer.dart';
import 'package:sqlite3/sqlite3.dart';

/// The window the app embeds with: `WordPieceTokenizer.encode`'s default.
const kEmbedderTokens = 128;

Future<void> main(List<String> args) async {
  final buildDir = Directory(args.isNotEmpty ? args[0] : 'build/corpus');
  final vocab = args.length > 1
      ? args[1]
      : '${Platform.environment['APPDATA']}\\com.ava\\ava\\embedding\\vocab.txt';
  if (!buildDir.existsSync()) throw StateError('${buildDir.path} not found');
  if (!File(vocab).existsSync()) throw StateError('$vocab not found: pass the embedding model\'s vocab.txt');

  final tokenizer = await WordPieceTokenizer.loadFromFile(vocab);
  final halves = [
    for (final f in buildDir.listSync().whereType<File>())
      if (RegExp(r'(?:^|[\\/])(?:game-[a-z]+|online)\.sqlite$').hasMatch(f.path)) f.path,
  ]..sort();
  if (halves.isEmpty) throw StateError('no game-*.sqlite or online.sqlite in ${buildDir.path}');

  final byKind = <String, List<_Chunk>>{};
  for (final path in halves) {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      final tables = db.select("SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'lore_chunks'");
      if (tables.isEmpty) continue;
      for (final r in db.select('SELECT kind, title, body FROM lore_chunks')) {
        final title = r['title'] as String;
        final tokens = tokenizer.encode('$title\n\n${r['body'] as String}', maxSequenceLength: 1 << 20).length;
        (byKind[r['kind'] as String] ??= []).add(_Chunk(title, tokens));
      }
    } finally {
      db.close();
    }
  }

  final out = StringBuffer()
    ..writeln('Chunk text vs the embedder window ($kEmbedderTokens word pieces incl. [CLS]/[SEP])')
    ..writeln('halves: ${halves.join(', ')}')
    ..writeln();
  var all = 0, allOver = 0;
  for (final kind in byKind.keys.toList()..sort()) {
    final chunks = byKind[kind]!;
    final lengths = [for (final c in chunks) c.tokens]..sort();
    final over = chunks.where((c) => c.tokens > kEmbedderTokens).toList();
    // Share of the whole kind's text the embedder never sees.
    final total = lengths.fold<int>(0, (a, b) => a + b);
    final lost = over.fold<int>(0, (a, c) => a + c.tokens - kEmbedderTokens);
    all += chunks.length;
    allOver += over.length;
    out.writeln('${kind.padRight(10)} ${chunks.length.toString().padLeft(6)} chunks  '
        'over ${over.length.toString().padLeft(5)} (${_pct(over.length, chunks.length)})  '
        'tokens median ${_at(lengths, .5)}  p95 ${_at(lengths, .95)}  max ${lengths.last}  '
        'text unseen ${_pct(lost, total)}');
    if (over.isNotEmpty) {
      over.sort((a, b) => b.tokens.compareTo(a.tokens));
      for (final c in over.take(3)) {
        out.writeln('             longest: ${c.tokens} tokens  ${c.title}');
      }
    }
  }
  out
    ..writeln()
    ..writeln('all: $allOver of $all chunks go past the window (${_pct(allOver, all)})');
  Directory('reports').createSync(recursive: true);
  File('reports/chunk_tokens.txt').writeAsStringSync(out.toString());
  stdout.write(out);
}

class _Chunk {
  _Chunk(this.title, this.tokens);
  final String title;
  final int tokens;
}

int _at(List<int> sorted, double q) => sorted[((sorted.length - 1) * q).round()];

String _pct(int part, int whole) => whole == 0 ? '0%' : '${(100 * part / whole).toStringAsFixed(1)}%';
