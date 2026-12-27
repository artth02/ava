import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../llm/llama_server_manager.dart' show ProcessStarter, HealthProbe;
import '../logging/console_log.dart';
import '../platform/process_job.dart';
import 'qwen_files.dart';

enum QwenServerStatus { stopped, starting, ready, unavailable }

/// The voice to clone: a clip of it and exactly what it says.
class QwenReference {
  const QwenReference({required this.name, required this.wav, required this.text});

  /// The name the server registers it under, sent as `voice` with every line.
  final String name;
  final Uint8List wav;

  /// The words spoken in [wav], word for word (the model aligns on them).
  final String text;
}

/// POSTs [body] (JSON) to [uri]; throws unless the server answered 200.
/// Overridable in tests.
typedef QwenPost = Future<Uint8List> Function(Uri uri, String body, Duration timeout);

Future<Uint8List> _httpPost(Uri uri, String body, Duration timeout) async {
  final res = await http
      .post(uri, headers: {'Content-Type': 'application/json'}, body: body)
      .timeout(timeout);
  if (res.statusCode != 200) {
    throw HttpException('HTTP ${res.statusCode}: ${utf8.decode(res.bodyBytes, allowMalformed: true)}', uri: uri);
  }
  return res.bodyBytes;
}

Future<bool> _healthProbe(Uri uri) async {
  try {
    final res = await http.get(uri).timeout(const Duration(milliseconds: 800));
    return res.statusCode == 200;
  } catch (_) {
    return false;
  }
}

/// Owner of one `tts-server` (qwentts.cpp): started the first time a reply
/// needs it, the model loaded once and kept, the cloned voice registered when
/// it answers. Mirrors `LlamaServerManager`: it only ever kills what this app
/// spawned, and the process is in the app's Job Object, so it dies with the
/// app even on a crash.
class QwenServerManager {
  QwenServerManager({
    required this.files,
    required this.reference,
    this.port = 8190,
    this.log,
    this.startupTimeout = const Duration(seconds: 90),
    this.processJob,
    ProcessStarter? starter,
    HealthProbe? probe,
    QwenPost? post,
  })  : _starter = starter ?? Process.start,
        _probe = probe ?? _healthProbe,
        _post = post ?? _httpPost;

  /// Resolves the program and models when the server is about to start; null
  /// while something is not installed.
  final Future<QwenFiles?> Function() files;

  /// The voice to clone, read when the server is up.
  final Future<QwenReference> Function() reference;
  final int port;
  final ConsoleLog? log;

  /// Loading the 2 GB model takes seconds, more on a cold disk cache.
  final Duration startupTimeout;
  final ProcessJob? processJob;

  final ProcessStarter _starter;
  final HealthProbe _probe;
  final QwenPost _post;

  Process? _process;
  QwenServerStatus _status = QwenServerStatus.stopped;
  Future<QwenServerStatus>? _starting;
  String? _voice;

  QwenServerStatus get status => _status;
  bool get isReady => _status == QwenServerStatus.ready;

  /// The name of the registered cloned voice; null until [ensureRunning] is done.
  String? get voiceName => _voice;
  Uri get speechUri => Uri.parse('http://127.0.0.1:$port/v1/audio/speech');
  Uri get _voicesUri => Uri.parse('http://127.0.0.1:$port/v1/audio/voices');
  Uri get healthUri => Uri.parse('http://127.0.0.1:$port/health');

  /// Idempotent: a second call while starting joins the first. Never throws;
  /// a start that fails is [QwenServerStatus.unavailable] and is tried again
  /// the next time (a model installed meanwhile, a port that was busy).
  Future<QwenServerStatus> ensureRunning() {
    if (_status == QwenServerStatus.ready) return Future.value(_status);
    return _starting ??= _spawn().whenComplete(() => _starting = null);
  }

  Future<QwenServerStatus> _spawn() async {
    _status = QwenServerStatus.starting;
    final QwenFiles? found;
    try {
      found = await files();
    } catch (e) {
      log?.warning('Qwen voice files lookup failed: $e');
      return _status = QwenServerStatus.unavailable;
    }
    if (found == null) {
      log?.warning('Qwen voice not installed — no speech emitted');
      return _status = QwenServerStatus.unavailable;
    }

    log?.info('Starting the Qwen voice server on :$port');
    try {
      _process = await _starter(found.server, [
        '--model', found.talker,
        '--codec', found.codec,
        '--device', 'CPU',
        '--lang', 'English',
        '--host', '127.0.0.1',
        '--port', '$port',
      ]);
    } catch (e) {
      log?.error('Failed to start the Qwen voice server: $e');
      return _status = QwenServerStatus.unavailable;
    }
    final proc = _process!;
    processJob?.assign(proc.pid);
    void tail(Stream<List<int>> s) => s
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((l) {
      if (l.trim().isNotEmpty) log?.info('[qwen] $l');
    });
    tail(proc.stdout);
    tail(proc.stderr);
    var died = false;
    unawaited(proc.exitCode.then((code) {
      died = true;
      if (identical(_process, proc)) {
        _process = null;
        _status = QwenServerStatus.stopped;
        _voice = null;
        log?.info('Qwen voice server exited ($code)');
      }
    }));

    final deadline = DateTime.now().add(startupTimeout);
    while (DateTime.now().isBefore(deadline) && !died) {
      if (await _probe(healthUri)) {
        try {
          final ref = await reference();
          await _post(
            _voicesUri,
            jsonEncode({
              'name': ref.name,
              'ref_text': ref.text,
              'wav_b64': base64Encode(ref.wav),
            }),
            const Duration(seconds: 60),
          );
          _voice = ref.name;
        } catch (e) {
          log?.error('The Qwen voice server would not take the voice: $e');
          await dispose();
          return _status = QwenServerStatus.unavailable;
        }
        log?.success('Qwen voice ready on :$port (pid ${proc.pid})');
        return _status = QwenServerStatus.ready;
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }

    log?.error('The Qwen voice server did not answer within '
        '${startupTimeout.inSeconds} s');
    await dispose();
    return _status = QwenServerStatus.unavailable;
  }

  /// One line in the cloned voice: the server's WAV (24 kHz, 16-bit mono).
  /// [seed] fixes the take; [temperature] stays at the model's usual 0.9.
  Future<Uint8List> synthesize(String text, {int seed = 1, double temperature = 0.9}) {
    final voice = _voice;
    if (!isReady || voice == null) {
      throw StateError('the Qwen voice server is not ready');
    }
    return _post(
      speechUri,
      jsonEncode({
        'input': text,
        'voice': voice,
        'language': 'English',
        'response_format': 'wav',
        'seed': seed,
        'temperature': temperature,
      }),
      const Duration(seconds: 60),
    );
  }

  /// Kills what this app spawned (hooked into `main.dart`'s `_killEngines`).
  Future<void> dispose() async {
    final proc = _process;
    _process = null;
    _status = QwenServerStatus.stopped;
    _voice = null;
    if (proc == null) return;
    log?.info('Stopping the Qwen voice server (pid ${proc.pid})');
    proc.kill(ProcessSignal.sigkill);
  }
}
