import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../logging/console_log.dart';
import '../platform/process_job.dart';
import 'llama_paths.dart';

enum LlamaServerStatus { stopped, starting, ready, unavailable }

/// Spawns [Process.start] — overridable in tests so no real process launches.
typedef ProcessStarter = Future<Process> Function(
    String executable, List<String> args);

/// Probes server health — overridable in tests.
typedef HealthProbe = Future<bool> Function(Uri healthUri);

Future<bool> _defaultHealthProbe(Uri uri) async {
  try {
    final res = await http.get(uri).timeout(const Duration(milliseconds: 800));
    // 200 once loaded; 503 while the model is still loading — either means
    // the process is up and answering HTTP, only 200 means ready.
    return res.statusCode == 200;
  } catch (_) {
    return false;
  }
}

/// Lifecycle owner for a persistent `llama-server` (llama.cpp), lore-only.
/// Mirrors [WhisperServerManager]: spawn lazily when lore actually needs
/// generation, kill only what this app spawned.
class LlamaServerManager {
  LlamaServerManager({
    required this.modelFileName,
    this.port = 8178,
    this.contextSize = 2048,
    this.gpuLayers = 99,
    int? threads,
    this.log,
    this.startupTimeout = const Duration(seconds: 45),
    this.processJob,
    ProcessStarter? starter,
    HealthProbe? probe,
    Future<String?> Function()? resolveBinary,
    Future<String?> Function()? resolveModel,
  })  : threads = threads ?? llamaThreads(),
        _starter = starter ?? Process.start,
        _probe = probe ?? _defaultHealthProbe,
        _resolveBinary = resolveBinary ?? resolveLlamaBinary,
        _resolveModel = resolveModel ?? (() => resolveLlamaModel(modelFileName));

  final String modelFileName;
  final int port;
  final int contextSize;

  /// `-ngl` — harmless on a CPU-only build (silently ignored), lets a GPU
  /// build use it without a separate code path.
  final int gpuLayers;
  final int threads;
  final ConsoleLog? log;
  final Duration startupTimeout;

  /// Ties the spawned process to this app's own lifetime — see
  /// `WindowsProcessJob`. Null (no-op) off Windows or in tests.
  final ProcessJob? processJob;

  final ProcessStarter _starter;
  final HealthProbe _probe;
  final Future<String?> Function() _resolveBinary;
  final Future<String?> Function() _resolveModel;

  Process? _process;
  LlamaServerStatus _status = LlamaServerStatus.stopped;

  /// Coalesces concurrent [ensureRunning] callers onto one spawn attempt.
  Future<LlamaServerStatus>? _starting;

  LlamaServerStatus get status => _status;
  bool get isReady => _status == LlamaServerStatus.ready;
  Uri get chatCompletionsUri =>
      Uri.parse('http://127.0.0.1:$port/v1/chat/completions');
  Uri get healthUri => Uri.parse('http://127.0.0.1:$port/health');

  /// Idempotent — a second call while already ready/starting joins the first;
  /// never throws (a failed spawn resolves to [LlamaServerStatus.unavailable]).
  Future<LlamaServerStatus> ensureRunning() {
    if (_status == LlamaServerStatus.ready) return Future.value(_status);
    return _starting ??= _spawn().whenComplete(() => _starting = null);
  }

  Future<LlamaServerStatus> _spawn() async {
    _status = LlamaServerStatus.starting;

    final String? binary;
    final String? modelPath;
    try {
      binary = await _resolveBinary();
      modelPath = await _resolveModel();
    } catch (e) {
      log?.warning('llama-server resolution failed: $e');
      _status = LlamaServerStatus.unavailable;
      return _status;
    }
    if (binary == null || modelPath == null) {
      log?.warning('llama-server not usable (binary: ${binary ?? "missing"}, '
          'model: ${modelPath ?? "missing"})');
      _status = LlamaServerStatus.unavailable;
      return _status;
    }

    final args = <String>[
      '-m', modelPath,
      '--host', '127.0.0.1',
      '--port', '$port',
      '-c', '$contextSize',
      '-t', '$threads',
      '-ngl', '$gpuLayers',
      '--jinja',
      '--reasoning-format', 'none',
      '--reasoning-budget', '0',
      '-np', '1',
      '--no-webui',
    ];
    log?.info('Spawning llama-server on :$port (${_basename(modelPath)}, $threads threads)');
    try {
      _process = await _starter(binary, args);
    } catch (e) {
      log?.error('Failed to start llama-server: $e');
      _status = LlamaServerStatus.unavailable;
      return _status;
    }
    processJob?.assign(_process!.pid);
    _process!.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((l) {
      if (l.trim().isNotEmpty) log?.info('[llama] $l');
    });
    _process!.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((l) {
      if (l.trim().isNotEmpty) log?.info('[llama] $l');
    });

    final deadline = DateTime.now().add(startupTimeout);
    while (DateTime.now().isBefore(deadline)) {
      if (await _probe(healthUri)) {
        _status = LlamaServerStatus.ready;
        log?.success('llama-server ready on :$port '
            '(${_basename(modelPath)}, pid ${_process!.pid})');
        return _status;
      }
      if (_process == null) break; // died during startup
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }

    log?.error('llama-server did not answer within '
        '${startupTimeout.inSeconds}s — lore falls back to template');
    await dispose();
    _status = LlamaServerStatus.unavailable;
    return _status;
  }

  /// SIGKILL what this app spawned — hooked into `main.dart`'s `_killEngines`
  /// alongside `WhisperServerManager.dispose`.
  Future<void> dispose() async {
    final proc = _process;
    _process = null;
    _status = LlamaServerStatus.stopped;
    if (proc == null) return;
    log?.info('Stopping llama-server (pid ${proc.pid})');
    proc.kill(ProcessSignal.sigkill);
    unawaited(proc.exitCode
        .then((code) => log?.info('llama-server (pid ${proc.pid}) exited ($code)')));
  }

  String _basename(String path) =>
      path.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).last;
}
