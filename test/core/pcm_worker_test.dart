import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ava/core/audio/pcm_worker.dart';
import 'package:flutter_test/flutter_test.dart';

// The job factories must be top-level so they can run inside the worker isolate.

class _EchoJob implements PcmJob {
  _EchoJob(this.config);
  final Map<String, Object?> config;

  @override
  String run(Uint8List pcm16) {
    final blockMs = config['blockMs'] as int? ?? 0;
    if (blockMs > 0) sleep(Duration(milliseconds: blockMs)); // a blocking decode
    if (config['throwOnEmpty'] == true && pcm16.isEmpty) {
      throw StateError('nothing to decode');
    }
    if (config['dieOnRun'] == true) Isolate.current.kill(priority: Isolate.immediate);
    return 'len=${pcm16.length} first=${pcm16.isEmpty ? -1 : pcm16.first}';
  }

  @override
  void dispose() {
    final marker = config['disposedMarker'] as String?;
    if (marker != null) File(marker).writeAsStringSync('disposed');
  }
}

PcmJob _echoFactory(Object? config, void Function(String, String) log) {
  log('info', 'job built');
  return _EchoJob(Map<String, Object?>.from(config! as Map));
}

PcmJob _brokenFactory(Object? config, void Function(String, String) log) =>
    throw StateError('model is corrupt');

void main() {
  Future<PcmWorker> spawn(Map<String, Object?> config,
      {List<String>? logs}) {
    return PcmWorker.spawn(
      factory: _echoFactory,
      config: config,
      onLog: logs == null ? null : (l, m) => logs.add('$l: $m'),
    );
  }

  test('runs a job in another isolate and returns its text', () async {
    final w = await spawn({});
    addTearDown(w.dispose);
    expect(await w.run(Uint8List.fromList([7, 8, 9])), 'len=3 first=7');
  });

  test('forwards the job\'s log lines to the owner', () async {
    final logs = <String>[];
    final w = await spawn({}, logs: logs);
    addTearDown(w.dispose);
    await w.run(Uint8List(2));
    expect(logs, contains('info: job built'));
  });

  test('a job that cannot be built fails spawn with its own message', () async {
    await expectLater(
      PcmWorker.spawn(factory: _brokenFactory),
      throwsA(isA<StateError>()
          .having((e) => e.message, 'message', contains('model is corrupt'))),
    );
  });

  test('requests are answered in order', () async {
    final w = await spawn({});
    addTearDown(w.dispose);
    final results = await Future.wait([
      for (var i = 0; i < 5; i++) w.run(Uint8List.fromList([i])),
    ]);
    expect(results, [for (var i = 0; i < 5; i++) 'len=1 first=$i']);
  });

  test('a job that throws fails that request only; the worker lives on',
      () async {
    final w = await spawn({'throwOnEmpty': true});
    addTearDown(w.dispose);
    await expectLater(
      w.run(Uint8List(0)),
      throwsA(isA<StateError>()
          .having((e) => e.message, 'message', contains('nothing to decode'))),
    );
    expect(await w.run(Uint8List.fromList([1])), 'len=1 first=1');
  });

  test('a blocking decode does not block the calling isolate', () async {
    final w = await spawn({'blockMs': 400});
    addTearDown(w.dispose);
    await w.run(Uint8List(1)); // let start-up settle

    var ticks = 0;
    final timer = Timer.periodic(const Duration(milliseconds: 10), (_) => ticks++);
    final sw = Stopwatch()..start();
    await w.run(Uint8List(1));
    timer.cancel();

    expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(380));
    // Had the 400 ms decode run on this isolate, the timer could not have fired
    // (it would tick once, after the fact); on a free isolate it fires ~40x.
    expect(ticks, greaterThan(15));
  });

  test('dispose fails waiting requests and disposes the job', () async {
    final dir = Directory.systemTemp.createTempSync('ava_worker_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final marker = '${dir.path}/disposed.txt';
    final w = await spawn({'blockMs': 300, 'disposedMarker': marker});

    final pending = w.run(Uint8List(1));
    final failed = expectLater(pending, throwsA(isA<StateError>()));
    await w.dispose();
    await failed;

    expect(File(marker).existsSync(), isTrue, reason: 'job.dispose() ran');
    await expectLater(w.run(Uint8List(1)), throwsA(isA<StateError>()));
  });

  test('an isolate that dies mid-request fails the request, not hangs',
      () async {
    final w = await spawn({'dieOnRun': true});
    addTearDown(w.dispose);
    await expectLater(
      w.run(Uint8List(1)).timeout(const Duration(seconds: 5)),
      throwsA(isA<StateError>()),
    );
  });
}
