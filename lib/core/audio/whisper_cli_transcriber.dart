import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../logging/console_log.dart';
import 'pcm.dart';
import 'speech_transcriber.dart';
import 'whisper_model.dart';

/// Fallback STT: one `whisper-cli` process per utterance (used when
/// `whisper-server` could not start). Slower than the server by the process
/// spawn + model load each call, but self-contained.
///
/// Binary: `assets/bin/whisper-cli[.exe]` next to the app → PATH
/// (`whisper-cli` / `whisper` / `main`). Model: see [resolveWhisperModel].
class WhisperCliTranscriber implements SpeechTranscriber {
  WhisperCliTranscriber({
    this.log,
    this.modelPref = WhisperModelPref.auto,
  });

  final ConsoleLog? log;
  final WhisperModelPref modelPref;

  String? _binary;
  String? _model;
  bool _resolved = false;

  Future<void> _resolve() async {
    if (_resolved) return;
    _resolved = true;
    _binary = await resolveWhisperBinary('whisper-cli',
        aliases: const ['whisper', 'main']);
    _model = await resolveWhisperModel(modelPref);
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

    final Directory tmpDir;
    try {
      tmpDir = await getTemporaryDirectory();
      await tmpDir.create(recursive: true);
    } catch (e) {
      log?.warning('whisper-cli: no temp dir ($e)');
      return '';
    }
    final wav = File(p.join(
      tmpDir.path,
      'ava-utt-${DateTime.now().microsecondsSinceEpoch}.wav',
    ));

    try {
      await wav.writeAsBytes(pcm16ToWav(pcm16), flush: true);
      final r = await Process.run(_binary!, <String>[
        '-m', _model!,
        '-f', wav.path,
        '-l', language,
        '-nt', // no timestamps
        '-np', // no progress prints
        '-bs', '${modelPref.beamSize}',
        '-bo', '${modelPref.beamSize}',
        '-t', '${whisperThreads()}',
        '-mc', '0', // no cross-segment context (single short utterance)
      ]).timeout(const Duration(seconds: 30));

      if (r.exitCode != 0) {
        log?.warning('whisper-cli exit ${r.exitCode}: ${r.stderr}');
      }
      return cleanWhisperText(r.stdout as String);
    } catch (e) {
      log?.warning('whisper-cli failed: $e');
      return '';
    } finally {
      try {
        if (wav.existsSync()) wav.deleteSync();
      } catch (_) {}
    }
  }
}
