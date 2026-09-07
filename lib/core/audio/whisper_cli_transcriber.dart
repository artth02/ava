import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../logging/console_log.dart';
import 'pcm.dart';
import 'speech_transcriber.dart';

/// Offline STT via a bundled `whisper-cli` (whisper.cpp) binary + a ggml model.
///
/// Neither is committed (too large). Resolution order:
///   binary : `assets/bin/whisper-cli[.exe]` in the app dir → PATH `whisper-cli`
///            → PATH `whisper` → PATH `main`
///   model  : `<appSupport>/models/*.bin` (first, preferring names with the
///            language or "base"/"small") → `assets/models/*.bin` in the app dir
///
/// One `Process.run` per utterance (whisper-cli is not a daemon).
class WhisperCliTranscriber implements SpeechTranscriber {
  WhisperCliTranscriber({this.log});

  final ConsoleLog? log;

  String? _binary;
  String? _model;
  bool _resolved = false;

  Future<void> _resolve() async {
    if (_resolved) return;
    _resolved = true;
    _binary = await _findBinary();
    _model = await _findModel();
    if (_binary == null || _model == null) {
      log?.warning(
        'Whisper not usable (binary: ${_binary ?? "missing"}, '
        'model: ${_model ?? "missing"}). Voice trigger disabled — use the '
        'dev command field.',
      );
    }
  }

  @override
  Future<bool> isReady() async {
    await _resolve();
    return _binary != null && _model != null;
  }

  @override
  Future<String> describe() async {
    await _resolve();
    if (_binary == null || _model == null) return 'whisper (not installed)';
    return 'whisper-cli · ${p.basename(_model!)}';
  }

  @override
  Future<String> transcribe(
    Uint8List pcm16, {
    required String language,
  }) async {
    if (!await isReady()) return '';

    // getTemporaryDirectory() (~/Library/Caches/<bundle-id> on macOS) is not
    // guaranteed to exist — nothing creates it for an unsandboxed app.
    final Directory tmpDir;
    try {
      tmpDir = await getTemporaryDirectory();
      await tmpDir.create(recursive: true);
    } catch (e) {
      log?.warning('whisper-cli: no temp dir ($e)');
      return '';
    }
    final base = p.join(
      tmpDir.path,
      'ava-utt-${DateTime.now().microsecondsSinceEpoch}',
    );
    final wav = File('$base.wav');

    try {
      await wav.writeAsBytes(pcm16ToWav(pcm16), flush: true);
      final r = await Process.run(_binary!, [
        '-m', _model!,
        '-f', wav.path,
        '-l', language,
        '-nt', // no timestamps
        '-np', // no progress prints
        '-otxt',
        '-of', base,
      ]).timeout(const Duration(seconds: 30));

      if (r.exitCode != 0) {
        log?.warning('whisper-cli exit ${r.exitCode}: ${r.stderr}');
        return _clean(r.stdout as String); // some builds still print to stdout
      }

      final txt = File('$base.txt');
      final text = txt.existsSync()
          ? await txt.readAsString()
          : (r.stdout as String);
      return _clean(text);
    } catch (e) {
      log?.warning('whisper-cli failed: $e');
      return '';
    } finally {
      _bestEffortDelete(wav);
      _bestEffortDelete(File('$base.txt'));
    }
  }

  String _clean(String raw) {
    final t = raw
        .replaceAll(RegExp(r'\[[^\]]*\]'), '') // stray [timestamps]
        .replaceAll(RegExp(r'\((?:blank_audio|music|silence)\)',
            caseSensitive: false), '')
        .trim();
    // Whisper emits "[BLANK_AUDIO]" / "you" / "." for pure silence.
    if (t.isEmpty || RegExp(r'^[.\s]*$').hasMatch(t)) return '';
    return t;
  }

  void _bestEffortDelete(File f) {
    try {
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  Future<String?> _findBinary() async {
    final exe = Platform.isWindows ? 'whisper-cli.exe' : 'whisper-cli';
    final bundled =
        p.join(File(Platform.resolvedExecutable).parent.path, exe);
    if (File(bundled).existsSync()) return bundled;
    for (final name in ['whisper-cli', 'whisper', 'main']) {
      final onPath = await _which(name);
      if (onPath != null) return onPath;
    }
    return null;
  }

  Future<String?> _findModel() async {
    final dirs = <String>[
      p.join((await getApplicationSupportDirectory()).path, 'models'),
      p.join(File(Platform.resolvedExecutable).parent.path, 'models'),
    ];
    for (final d in dirs) {
      final dir = Directory(d);
      if (!dir.existsSync()) continue;
      final bins = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.bin'))
          .toList()
        ..sort((a, b) => _modelRank(a.path).compareTo(_modelRank(b.path)));
      if (bins.isNotEmpty) return bins.first.path;
    }
    return null;
  }

  int _modelRank(String path) {
    final n = p.basename(path).toLowerCase();
    if (n.contains('small')) return 0;
    if (n.contains('base')) return 1;
    if (n.contains('medium')) return 2;
    if (n.contains('tiny')) return 3;
    return 4;
  }

  Future<String?> _which(String name) async {
    try {
      final r = await Process.run(
        Platform.isWindows ? 'where' : 'which',
        [name],
      );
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
}
