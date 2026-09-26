import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Shared llama.cpp resolution helpers, used by [LlamaServerManager] —
/// mirrors `whisper_model.dart`'s role for whisper.cpp.

/// Which tier of Qwen3 `LlmLorePolisher` runs — same family and chat
/// template as each other, so nothing about the prompt builder changes
/// between them (`docs/lore-rag-plan.md`, tiered-generation decision): only
/// the file downloaded and the context size differ.
enum LoreModel {
  /// `Qwen3-0.6B-Q4_K_M.gguf` (~397 MB) — default; ships lore without a
  /// large opt-in download.
  fast,

  /// `Qwen3-1.7B-Q4_K_M.gguf` (~1.1 GB) — better phrasing, opt-in upgrade.
  quality;

  static LoreModel fromId(String? id) => switch (id) {
        'quality' => LoreModel.quality,
        _ => LoreModel.fast,
      };

  String get id => name;

  String get fileName => switch (this) {
        LoreModel.fast => 'Qwen3-0.6B-Q4_K_M.gguf',
        LoreModel.quality => 'Qwen3-1.7B-Q4_K_M.gguf',
      };

  /// The prompt's own variable budget is ~350 tokens (`docs/lore-rag-plan.md`
  /// §6) — `fast` keeps a smaller context so RAM/prefill stay in step with
  /// the lighter model; `quality` gets the original plan's headroom.
  int get contextSize => switch (this) {
        LoreModel.fast => 1024,
        LoreModel.quality => 2048,
      };
}

/// Directories `llama-server(.exe)` may live in, most-preferred first.
Future<List<String>> llamaBinaryDirs() async {
  try {
    return [
      p.join((await getApplicationSupportDirectory()).path, 'bin', 'llama'),
    ];
  } catch (_) {
    return const []; // no platform channel (tests, headless tools)
  }
}

/// Resolve `llama-server`: bundled next to the app first, then the copy the
/// app downloaded ([binDirs]), then PATH.
Future<String?> resolveLlamaBinary({List<String>? binDirs}) async {
  const exe = 'llama-server';
  final name = Platform.isWindows ? '$exe.exe' : exe;
  final bundled = p.join(File(Platform.resolvedExecutable).parent.path, name);
  if (File(bundled).existsSync()) return bundled;
  for (final dir in binDirs ?? await llamaBinaryDirs()) {
    final hit = _findFile(dir, name);
    if (hit != null) return hit;
  }
  return _which(exe);
}

/// Resolve a GGUF file by exact name under `<app-support>/models/` (the same
/// folder whisper's `.bin` files live in). [dirs] overrides the search path
/// (tests).
Future<String?> resolveLlamaModel(String fileName, {List<String>? dirs}) async {
  for (final dir in dirs ?? await _modelDirs()) {
    final hit = File(p.join(dir, fileName));
    if (hit.existsSync()) return hit.path;
  }
  return null;
}

Future<List<String>> _modelDirs() async =>
    <String>[p.join((await getApplicationSupportDirectory()).path, 'models')];

/// Threads for `llama-server`: half the cores, at most 4 — leaves room for
/// whisper/sherpa and the game itself running alongside it. Measured with
/// `tool/lore/eval_lore.dart` on a 24-thread i9-12900K (Qwen3-0.6B): 4
/// threads polish a lore answer in ~5% more time than 12 (faster prompt,
/// ~14% slower generation) for a third of the busy cores; past the
/// performance cores, extra threads only burn CPU.
int llamaThreads() => (Platform.numberOfProcessors ~/ 2).clamp(2, 4);

String? _findFile(String dir, String name, {int depth = 2}) {
  final d = Directory(dir);
  if (!d.existsSync()) return null;
  for (final e in d.listSync()) {
    if (e is File && p.basename(e.path).toLowerCase() == name.toLowerCase()) {
      return e.path;
    }
  }
  if (depth > 0) {
    for (final e in d.listSync().whereType<Directory>()) {
      final hit = _findFile(e.path, name, depth: depth - 1);
      if (hit != null) return hit;
    }
  }
  return null;
}

Future<String?> _which(String name) async {
  try {
    final r = await Process.run(Platform.isWindows ? 'where' : 'which', [name]);
    if (r.exitCode != 0) return null;
    final line = (r.stdout as String)
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .firstWhere((s) => s.isNotEmpty, orElse: () => '');
    return line.isEmpty ? null : line;
  } catch (_) {
    return null;
  }
}
