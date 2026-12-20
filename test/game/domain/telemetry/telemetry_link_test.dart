import 'dart:async';

import 'package:ava/game/domain/telemetry/game_telemetry.dart';
import 'package:ava/game/domain/telemetry/telemetry_link.dart';
import 'package:flutter_test/flutter_test.dart';

/// Each connection plays the next script.
class _Scripted implements GameTelemetry {
  _Scripted(this.scripts);

  final List<Stream<LiveState> Function()> scripts;
  final passphrases = <String>[];
  var cancelled = false;

  @override
  Stream<LiveState> watch(String passphrase) {
    passphrases.add(passphrase);
    return scripts[(passphrases.length - 1).clamp(0, scripts.length - 1)]();
  }
}

Stream<LiveState> Function() _fails(TelemetryFailureKind kind) => () => Stream.error(TelemetryFailure(kind));

const _state = LiveState(warnings: {LiveWarning.missile});

void main() {
  test('a refused passphrase is never tried again', () async {
    final source = _Scripted([_fails(TelemetryFailureKind.refused)]);
    final seen = await keepConnected(source, 'x', backoff: (_) => Duration.zero).toList();

    expect(seen.map((c) => c.status), [TelemetryStatus.connecting, TelemetryStatus.passphraseRefused]);
    expect(source.passphrases, ['x']);
  });

  test('tries again until the game answers, then drops the state when it freezes', () async {
    final attempts = <int>[];
    final live = StreamController<LiveState>();
    final source = _Scripted([
      _fails(TelemetryFailureKind.unavailable),
      _fails(TelemetryFailureKind.unavailable),
      () => live.stream,
      () => StreamController<LiveState>().stream,
    ]);
    final seen = <TelemetryConnection>[];
    final sub = keepConnected(source, 'x', backoff: (n) {
      attempts.add(n);
      return Duration.zero;
    }).listen(seen.add);
    await pumpEventQueue();
    live.add(_state);
    await pumpEventQueue();
    live.addError(const TelemetryFailure(TelemetryFailureKind.frozen));
    await pumpEventQueue();
    await sub.cancel();

    expect(seen.map((c) => c.status), [
      TelemetryStatus.connecting,
      TelemetryStatus.notOffered,
      TelemetryStatus.notOffered,
      TelemetryStatus.connected,
      TelemetryStatus.frozen,
    ]);
    expect(seen[3].state, _state);
    expect(seen.last.state, isNull);
    // The wait starts over after a good connection.
    expect(attempts, [0, 1, 0]);
  });

  test('cancelling closes the connection and stops retrying', () async {
    var closed = false;
    final source = _Scripted([() => StreamController<LiveState>(onCancel: () => closed = true).stream]);
    final sub = keepConnected(source, 'x').listen((_) {});
    await pumpEventQueue();
    await sub.cancel();

    expect(closed, isTrue);
    expect(source.passphrases, hasLength(1));
  });

  test('waits 1, 2, 4… up to 30 seconds', () {
    expect([for (var i = 0; i < 7; i++) telemetryBackoff(i).inSeconds], [1, 2, 4, 8, 16, 30, 30]);
  });
}
