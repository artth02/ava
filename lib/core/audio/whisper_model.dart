import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Shared whisper.cpp resolution + output helpers, used by both the persistent
/// [WhisperServerManager] and the fallback [WhisperCliTranscriber].

/// English-only whisper.cpp model tier, persisted in settings. STT is English
/// only — the `.en` models are faster and more accurate at English than the
/// multilingual builds of the same size.
enum WhisperModelPref {
  /// `ggml-tiny.en` (~75 MB) — near-instant.
  fast,

  /// `ggml-base.en` (~142 MB) — the default.
  standard,

  /// `ggml-small.en` (~466 MB) — best accuracy, still well ahead of the
  /// multilingual `small` on speed.
  accurate;

  static WhisperModelPref fromId(String? id) => switch (id) {
        'fast' => WhisperModelPref.fast,
        'accurate' => WhisperModelPref.accurate,
        // legacy values ('small', 'turbo', 'tiny', 'base') land here
        _ => WhisperModelPref.standard,
      };

  String get id => name;

  /// Substring `resolveWhisperModel` looks for in a ggml filename.
  String get fileToken => switch (this) {
        WhisperModelPref.fast => 'tiny.en',
        WhisperModelPref.standard => 'base.en',
        WhisperModelPref.accurate => 'small.en',
      };

  /// Beam width for whisper.cpp. English `.en` decode is cheap at every size, so
  /// a wide beam costs little and helps on the command vocabulary.
  int get beamSize => 5;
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

    // Exact preference first. When several files match (a full-precision and a
    // quantized copy, say), take the smallest.
    final want = pref.fileToken; // 'tiny.en' | 'base.en' | 'small.en'
    final hit = bins
        .where((f) => p.basename(f.path).toLowerCase().contains(want))
        .toList()
      ..sort((a, b) => a.lengthSync().compareTo(b.lengthSync()));
    if (hit.isNotEmpty) return hit.first.path;

    // Nothing matched the preference — fall back to the best model present.
    bins.sort((a, b) => _autoRank(a.path).compareTo(_autoRank(b.path)));
    return bins.first.path;
  }
  return null;
}

int _autoRank(String path) {
  final n = p.basename(path).toLowerCase();
  // Prefer English `.en` families; larger = better when the preferred file is
  // missing.
  if (n.contains('medium.en')) return 0;
  if (n.contains('small.en')) return 1;
  if (n.contains('base.en')) return 2;
  if (n.contains('tiny.en')) return 3;
  // then any multilingual model that happens to be lying around
  if (n.contains('turbo') || n.contains('large')) return 4;
  if (n.contains('medium')) return 5;
  if (n.contains('small')) return 6;
  if (n.contains('base')) return 7;
  if (n.contains('tiny')) return 8;
  return 9;
}

/// Whether the ggml model for exactly [pref] is installed. Unlike
/// [resolveWhisperModel] this does not settle for another size: the Voice
/// settings need to know that *this* entry has its file.
Future<bool> whisperModelInstalled(
  WhisperModelPref pref, {
  List<String>? dirs,
}) async {
  for (final dir in dirs ?? await whisperModelDirs()) {
    final d = Directory(dir);
    if (!d.existsSync()) continue;
    final hit = d.listSync().whereType<File>().any((f) {
      final n = p.basename(f.path).toLowerCase();
      return n.endsWith('.bin') && n.contains(pref.fileToken);
    });
    if (hit) return true;
  }
  return false;
}

/// Where the app unpacks the whisper.cpp release it downloads itself.
Future<List<String>> whisperBinaryDirs() async {
  try {
    return [p.join((await getApplicationSupportDirectory()).path, 'bin', 'whisper')];
  } catch (_) {
    return const []; // no platform channel (tests, headless tools)
  }
}

/// First file called [name] under [dir], looking at most [depth] folders down (the
/// release zip may or may not wrap its files in a folder).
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

/// Resolve a whisper.cpp executable named [exe] (no extension): bundled next to
/// the app first, then the copy the app downloaded ([binDirs]), then PATH
/// (trying [exe] and any [aliases]).
Future<String?> resolveWhisperBinary(
  String exe, {
  List<String> aliases = const [],
  List<String>? binDirs,
}) async {
  final name = Platform.isWindows ? '$exe.exe' : exe;
  final bundled = p.join(File(Platform.resolvedExecutable).parent.path, name);
  if (File(bundled).existsSync()) return bundled;
  for (final dir in binDirs ?? await whisperBinaryDirs()) {
    final hit = _findFile(dir, name);
    if (hit != null) return hit;
  }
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

/// Threads to hand whisper.cpp: its own default (min(4, cores)). A command is a
/// second or two of audio, which decodes in a fraction of a second on a few
/// threads; using every core of a 16-24 thread CPU adds nothing but a burst of
/// load on the cores the game is using (whisper.cpp itself warns that more
/// threads than that can run slower).
int whisperThreads() => Platform.numberOfProcessors.clamp(1, 4);

/// Strip whisper.cpp noise ([timestamps], "(blank_audio)", bare punctuation).
/// Returns '' when nothing meaningful remains.
String cleanWhisperText(String raw) {
  final t = raw
      .replaceAll(RegExp(r'\[[^\]]*\]'), '')
      // parenthetical sound-effect captions: "(blank_audio)", "(dramatic
      // music)", "(bell dings)", "(applause)", …
      .replaceAll(
          RegExp(
              r'\([^)]*(?:blank_audio|audio|music|silence|ding|dings|bell|'
              r'applause|laughter|noise|beep|click|clatter|wind)[^)]*\)',
              caseSensitive: false),
          '')
      .trim();
  if (t.isEmpty || RegExp(r'^[.\s]*$').hasMatch(t)) return '';
  return t;
}

/// Phrases Whisper hallucinates almost verbatim when fed noise / silence
/// (training-data bleed from YouTube captions & subtitle credits). Matched
/// against the whole cleaned utterance, never as a substring — the command
/// grammar needs `[call] + [command]`, so none of these can be real input.
final Set<String> _whisperGhosts = {
  'you', 'thank you', 'thank you.', 'thanks for watching',
  'thanks for watching!', 'thank you for watching', 'please subscribe',
  'like and subscribe', 'see you next time', 'bye', 'bye bye', 'okay', 'so',
  'the', 'uh', 'um', 'yeah', 'hmm', 'i', "i'm sorry",
  'subtitles by the amara.org community', 'transcription by castingwords',
};

/// [cleanWhisperText] plus a hallucination gate. Use this on real STT output;
/// [cleanWhisperText] stays for unit-level bracket stripping.
String filterWhisperText(String raw) {
  final t = cleanWhisperText(raw);
  if (t.isEmpty) return '';
  final norm = t.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  final bare = norm.replaceAll(RegExp(r'[.!?,…]+$'), '');
  if (_whisperGhosts.contains(norm) || _whisperGhosts.contains(bare)) return '';
  return t;
}
