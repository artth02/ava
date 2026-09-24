import 'dart:async';
import 'dart:io';

import 'package:ava/core/llm/llama_server_manager.dart';
import 'package:ava/core/platform/process_job.dart';
import 'package:ava/core/platform/process_job_fake.dart';
import 'package:flutter_test/flutter_test.dart';

/// A fake [Process] the manager can "spawn" without touching the OS.
class _FakeProcess implements Process {
  _FakeProcess() : _exitCode = Completer<int>();
  final Completer<int> _exitCode;

  @override
  int get pid => 4242;

  @override
  Stream<List<int>> get stdout => const Stream.empty();
  @override
  Stream<List<int>> get stderr => const Stream.empty();
  @override
  IOSink get stdin => throw UnimplementedError('not used by LlamaServerManager');

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    if (!_exitCode.isCompleted) _exitCode.complete(0);
    return true;
  }

  @override
  Future<int> get exitCode => _exitCode.future;
}

/// A manager whose binary/model resolution is stubbed (no real filesystem or
/// PATH lookup), so tests exercise only the spawn/probe lifecycle.
LlamaServerManager _manager({
  ProcessStarter? starter,
  HealthProbe? probe,
  Duration startupTimeout = const Duration(seconds: 45),
  ProcessJob? processJob,
}) =>
    LlamaServerManager(
      modelFileName: 'Qwen3-0.6B-Q4_K_M.gguf',
      startupTimeout: startupTimeout,
      starter: starter ?? (exe, args) async => _FakeProcess(),
      probe: probe ?? (uri) async => true,
      resolveBinary: () async => 'llama-server',
      resolveModel: () async => 'Qwen3-0.6B-Q4_K_M.gguf',
      processJob: processJob,
    );

void main() {
  test('ensureRunning reaches ready once the probe answers', () async {
    var probeCalls = 0;
    final manager = _manager(probe: (uri) async => ++probeCalls >= 2);

    final status = await manager.ensureRunning();

    expect(status, LlamaServerStatus.ready);
    expect(manager.isReady, isTrue);
  });

  test('a probe that never succeeds times out to unavailable', () async {
    final manager = _manager(
      startupTimeout: const Duration(milliseconds: 50),
      probe: (uri) async => false,
    );

    final status = await manager.ensureRunning();

    expect(status, LlamaServerStatus.unavailable);
    expect(manager.isReady, isFalse);
  });

  test('missing binary/model resolves to unavailable without spawning', () async {
    var spawnCount = 0;
    final manager = LlamaServerManager(
      modelFileName: 'Qwen3-0.6B-Q4_K_M.gguf',
      starter: (exe, args) async {
        spawnCount++;
        return _FakeProcess();
      },
      probe: (uri) async => true,
      resolveBinary: () async => null,
      resolveModel: () async => 'Qwen3-0.6B-Q4_K_M.gguf',
    );

    final status = await manager.ensureRunning();

    expect(status, LlamaServerStatus.unavailable);
    expect(spawnCount, 0);
  });

  test('concurrent ensureRunning calls coalesce onto one spawn', () async {
    var spawnCount = 0;
    final manager = _manager(starter: (exe, args) async {
      spawnCount++;
      return _FakeProcess();
    });

    final results = await Future.wait(
        [manager.ensureRunning(), manager.ensureRunning(), manager.ensureRunning()]);

    expect(spawnCount, 1);
    expect(results, everyElement(LlamaServerStatus.ready));
  });

  test('a second ensureRunning once ready is a no-op', () async {
    var spawnCount = 0;
    final manager = _manager(starter: (exe, args) async {
      spawnCount++;
      return _FakeProcess();
    });

    await manager.ensureRunning();
    await manager.ensureRunning();

    expect(spawnCount, 1);
  });

  test('the spawned process is assigned to the process job', () async {
    final job = FakeProcessJob();
    final manager = _manager(processJob: job);

    await manager.ensureRunning();

    expect(job.assignedPids, [4242]); // _FakeProcess.pid
  });

  test('dispose on a never-started manager does nothing', () async {
    final manager = _manager();
    await manager.dispose(); // must not throw
    expect(manager.status, LlamaServerStatus.stopped);
  });

  test('dispose kills the spawned process and resets status', () async {
    final manager = _manager();
    await manager.ensureRunning();
    expect(manager.isReady, isTrue);

    await manager.dispose();

    expect(manager.status, LlamaServerStatus.stopped);
    expect(manager.isReady, isFalse);
  });
}
