import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Shared whisper.cpp resolution + output helpers, used by both the persistent
/// [WhisperServerManager] and the fallback [WhisperCliTranscriber].

/// Model-size preference persisted in settings.
enum WhisperModelPref {
  /// `ggml-tiny*` — fastest; weak on non-English, fine for short EN commands.
  tiny,

  /// `ggml-base*` — slower encode, more robust on unusual phrasing.
  base,

  /// `ggml-small*` — big accuracy jump for Portuguese/other languages.
  small,

  /// `ggml-large-v3-turbo*` — near-large accuracy, ~5x faster than large.
  turbo,

  /// Whatever is on disk, ranked turbo > medium > small > base > tiny.
  auto;

  static WhisperModelPref fromId(String? id) => switch (id) {
        'tiny' => WhisperModelPref.tiny,
        'base' => WhisperModelPref.base,
        'small' => WhisperModelPref.small,
        'turbo' => WhisperModelPref.turbo,
        _ => WhisperModelPref.auto,
      };

  String get id => name;

  /// Beam width to pass whisper.cpp. Greedy on `tiny` (speed); wide beam on
  /// `base`/`small` where the decode cost is small next to the Portuguese
  /// accuracy gain; narrow on `turbo`, whose 4-layer decoder is built to run
  /// near-greedy and whose encoder already dominates latency.
  int get beamSize => switch (this) {
        WhisperModelPref.tiny => 1,
        WhisperModelPref.turbo => 2,
        _ => 5,
      };
}

/// Directories a ggml `*.bin` may live in, most-preferred first.
Future<List<String>> whisperModelDirs() async => <String>[
      p.join((await getApplicationSupportDirectory()).path, 'models'),
      p.join(File(Platform.resolvedExecutable).parent.path, 'models'),
    ];

/// Resolve a ggml model file for [pref], or null when none is installed.
/// [dirs] overrides the search path (tests).
Future<String?> resolveWhisperModel(
  WhisperModelPref pref, {
  List<String>? dirs,
}) async {
  for (final dir in dirs ?? await whisperModelDirs()) {
    final d = Directory(dir);
    if (!d.existsSync()) continue;
    final bins = d
        .listSync()
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.bin'))
        .toList();
    if (bins.isEmpty) continue;

    // Exact preference first.
    if (pref != WhisperModelPref.auto) {
      final want = pref.id; // 'tiny' | 'base'
      final hit = bins.where((f) =>
          p.basename(f.path).toLowerCase().contains(want));
      if (hit.isNotEmpty) return hit.first.path;
    }

    bins.sort((a, b) => _autoRank(a.path).compareTo(_autoRank(b.path)));
    return bins.first.path;
  }
  return null;
}

int _autoRank(String path) {
  final n = p.basename(path).toLowerCase();
  if (n.contains('turbo') || n.contains('large')) return 0;
  if (n.contains('medium')) return 1;
  if (n.contains('small')) return 2;
  if (n.contains('base')) return 3;
  if (n.contains('tiny')) return 4;
  return 5;
}

/// Resolve a whisper.cpp executable named [exe] (no extension): bundled next to
/// the app first, then PATH (trying [exe] and any [aliases]).
Future<String?> resolveWhisperBinary(
  String exe, {
  List<String> aliases = const [],
}) async {
  final name = Platform.isWindows ? '$exe.exe' : exe;
  final bundled = p.join(File(Platform.resolvedExecutable).parent.path, name);
  if (File(bundled).existsSync()) return bundled;
  for (final candidate in <String>[exe, ...aliases]) {
    final onPath = await _which(candidate);
    if (onPath != null) return onPath;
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

/// Threads to hand whisper — all logical cores, capped for sanity.
int whisperThreads() => Platform.numberOfProcessors.clamp(1, 16);

/// Strip whisper.cpp noise ([timestamps], "(blank_audio)", bare punctuation).
/// Returns '' when nothing meaningful remains.
String cleanWhisperText(String raw) {
  final t = raw
      .replaceAll(RegExp(r'\[[^\]]*\]'), '')
      .replaceAll(
          RegExp(r'\((?:blank_audio|music|silence)\)', caseSensitive: false), '')
      .trim();
  if (t.isEmpty || RegExp(r'^[.\s]*$').hasMatch(t)) return '';
  return t;
}
