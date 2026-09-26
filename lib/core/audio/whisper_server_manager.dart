import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../logging/console_log.dart';
import '../platform/process_job.dart';
import 'whisper_model.dart';

enum WhisperServerStatus { ready, unavailable }

/// Lifecycle owner for a persistent `whisper-server` (whisper.cpp).
///
/// Keeps the ggml model resident so each command costs one HTTP round-trip
/// instead of a fresh `Process.run` + model load (ADR-01: spawn on boot,
/// kill only what we spawned).
class WhisperServerManager {
  WhisperServerManager({
    required this.modelPref,
    this.port = 8177,
    this.log,
    this.startupTimeout = const Duration(seconds: 25),
    this.processJob,
  });

  final WhisperModelPref modelPref;

  /// Launch language. Per-utterance language is sent as a form field on each
  /// request (verified to override this), so the manager does NOT depend on the
  /// assistant language and never relaunches when it changes.
  static const String launchLanguage = 'en';

  final int port;
  final ConsoleLog? log;
  final Duration startupTimeout;

  /// Ties the spawned process to this app's own lifetime — see
  /// `WindowsProcessJob`. Null (no-op) off Windows or in tests.
  final ProcessJob? processJob;

  Process? _process;
  WhisperServerStatus _status = WhisperServerStatus.unavailable;
  String? _modelPath;

  WhisperServerStatus get status => _status;
  bool get isReady => _status == WhisperServerStatus.ready;
  Uri get inferenceUri => Uri.parse('http://127.0.0.1:$port/inference');

  Future<WhisperServerStatus> ensureRunning() async {
    final binary = await resolveWhisperBinary('whisper-server');
    _modelPath = await resolveWhisperModel(modelPref);
    if (binary == null || _modelPath == null) {
      _status = WhisperServerStatus.unavailable;
      log?.warning(
        'whisper-server not usable (binary: ${binary ?? "missing"}, '
        'model: ${_modelPath ?? "missing"}). Falling back to whisper-cli.',
      );
      return _status;
    }
    return _spawn(binary, _modelPath!);
  }

  Future<WhisperServerStatus> _spawn(String exe, String model) async {
    // A previous instance (model change) may still be releasing the port.
    await _waitForPortFree();

    final args = <String>[
      '-m', model,
      '--port', '$port',
      '--host', '127.0.0.1',
      '-l', launchLanguage,
      '-t', '${whisperThreads()}',
      '-bs', '${modelPref.beamSize}',
      '-bo', '${modelPref.beamSize}',
      '-nt',
    ];
    log?.info('Spawning whisper-server on :$port  (${_basename(model)})');
    _process = await Process.start(exe, args);
    processJob?.assign(_process!.pid);
    _process!.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((l) {
      if (l.trim().isNotEmpty) log?.info('[whisper] $l');
    });
    _process!.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((l) {
      if (l.trim().isNotEmpty) log?.info('[whisper] $l');
    });

    final deadline = DateTime.now().add(startupTimeout);
    while (DateTime.now().isBefore(deadline)) {
      if (await _ping()) {
        _status = WhisperServerStatus.ready;
        log?.success(
          'whisper-server ready on :$port (${_basename(model)}, pid '
          '${_process!.pid})',
        );
        return _status;
      }
      if (_process == null) break; // died during startup
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }

    log?.error('whisper-server did not answer within '
        '${startupTimeout.inSeconds}s — using whisper-cli');
    await dispose();
    _status = WhisperServerStatus.unavailable;
    return _status;
  }

  Future<bool> _ping() async {
    try {
      final socket = await Socket.connect('127.0.0.1', port,
          timeout: const Duration(milliseconds: 500));
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Block (briefly) until nothing is listening on [port] — an old instance
  /// finishing its shutdown.
  Future<void> _waitForPortFree() async {
    for (var i = 0; i < 12; i++) {
      if (!await _ping()) return;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    log?.warning('Port $port still busy — spawning whisper-server anyway');
  }

  Future<void> dispose() async {
    final proc = _process;
    _process = null;
    _status = WhisperServerStatus.unavailable;
    if (proc == null) return;
    log?.info('Stopping whisper-server (pid ${proc.pid})');
    // SIGKILL (TerminateProcess on Windows) is synchronous — fire it and
    // return immediately rather than waiting on exitCode, which only ever
    // delayed shutdown for no benefit. Nothing downstream depends on this
    // resolving: _waitForPortFree() in _spawn() already re-polls the port
    // before the next launch.
    proc.kill(ProcessSignal.sigkill);
    unawaited(proc.exitCode.then((code) => log?.info(
        'whisper-server (pid ${proc.pid}) exited ($code)')));
  }

  String _basename(String path) =>
      path.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).last;
}
