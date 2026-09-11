import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../logging/console_log.dart';

enum OllamaStatus {
  /// A.V.A started the daemon and owns its lifecycle.
  spawned,

  /// An Ollama instance was already listening; A.V.A will not kill it.
  externalRunning,

  /// No daemon and no binary — callers fall back to [FakeIntentParser].
  unavailable,
}

/// ADR-01 lifecycle owner for the local Ollama server.
///
/// Resolution order on [ensureRunning]:
///   1. reuse an instance already answering on [baseUrl];
///   2. spawn the bundled `assets/bin/ollama(.exe)` if present;
///   3. spawn `ollama` from PATH;
///   4. give up ([OllamaStatus.unavailable]).
///
/// [dispose] only kills a daemon this manager [spawned] — never an external one.
class OllamaProcessManager {
  OllamaProcessManager({
    required this.binaryPath,
    this.baseUrl = 'http://127.0.0.1:11434',
    this.log,
    this.startupTimeout = const Duration(seconds: 20),
  });

  final String binaryPath;
  final String baseUrl;
  final ConsoleLog? log;
  final Duration startupTimeout;

  Process? _process;
  StreamSubscription<String>? _stderrSub;
  OllamaStatus _status = OllamaStatus.unavailable;

  OllamaStatus get status => _status;
  bool get isManaged => _process != null;

  Future<OllamaStatus> ensureRunning() async {
    if (await _ping()) {
      _status = OllamaStatus.externalRunning;
      log?.info('Ollama already serving at $baseUrl (external)');
      return _status;
    }

    final candidate = await _resolveExecutable();
    if (candidate == null) {
      _status = OllamaStatus.unavailable;
      log?.warning(
        'Ollama not found (checked "$binaryPath" and PATH). '
        'Intent parsing will use offline keyword rules.',
      );
      return _status;
    }
    return _spawn(candidate);
  }

  Future<String?> _resolveExecutable() async {
    if (File(binaryPath).existsSync()) return binaryPath;
    final probe = Platform.isWindows ? 'where' : 'which';
    try {
      final r = await Process.run(probe, <String>['ollama']);
      if (r.exitCode == 0) {
        final line = (r.stdout as String)
            .split(RegExp(r'\r?\n'))
            .map((s) => s.trim())
            .firstWhere((s) => s.isNotEmpty, orElse: () => '');
        return line.isEmpty ? null : line;
      }
    } catch (_) {/* probe tool missing */}
    return null;
  }

  Future<OllamaStatus> _spawn(String exe) async {
    final authority = Uri.parse(baseUrl).authority;
    log?.info('Spawning Ollama daemon: $exe serve  (OLLAMA_HOST=$authority)');
    _process = await Process.start(
      exe,
      <String>['serve'],
      environment: <String, String>{'OLLAMA_HOST': authority},
    );
    _stderrSub = _process!.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((l) {
      if (l.trim().isNotEmpty) log?.info('[ollama] $l');
    });

    final deadline = DateTime.now().add(startupTimeout);
    while (DateTime.now().isBefore(deadline)) {
      if (await _ping()) {
        _status = OllamaStatus.spawned;
        log?.success('Ollama daemon ready (pid ${_process!.pid})');
        return _status;
      }
      if (_process == null) break; // disposed during startup (window closed)
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }

    log?.error(
      'Ollama daemon did not answer within ${startupTimeout.inSeconds}s',
    );
    await dispose();
    _status = OllamaStatus.unavailable;
    return _status;
  }

  Future<bool> _ping() async {
    HttpClient? client;
    try {
      client = HttpClient()
        ..connectionTimeout = const Duration(milliseconds: 800);
      final req = await client.getUrl(Uri.parse('$baseUrl/api/version'));
      final res = await req.close();
      await res.drain<void>();
      return res.statusCode == 200;
    } catch (_) {
      return false;
    } finally {
      client?.close(force: true);
    }
  }

  /// Kills the managed daemon (if any). Safe to call multiple times.
  ///
  /// SIGKILL-first (like [WhisperServerManager]) with a short ceiling: this runs
  /// on the window-close path and a lingering child beats a frozen window.
  Future<void> dispose() async {
    final p = _process;
    _process = null;
    // Stop draining stderr first so `exitCode` can't stall on pipe handling.
    unawaited(_stderrSub?.cancel());
    _stderrSub = null;
    if (p == null) return;
    log?.info('Stopping Ollama daemon (pid ${p.pid})');
    p.kill(ProcessSignal.sigkill);
    await p.exitCode.timeout(const Duration(milliseconds: 800), onTimeout: () => -1);
  }
}
