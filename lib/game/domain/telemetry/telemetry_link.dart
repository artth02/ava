/// Keeps a connection to the game: what state it is in, and when to try again.
library;

import 'dart:async';

import 'game_telemetry.dart';

enum TelemetryStatus {
  off,
  gameNotRunning,
  passphraseNeeded,
  connecting,
  connected,
  frozen,
  passphraseRefused,
  notOffered,
}

class TelemetryConnection {
  const TelemetryConnection(this.status, [this.state]);

  final TelemetryStatus status;

  /// Only while [TelemetryStatus.connected].
  final LiveState? state;

  @override
  bool operator ==(Object other) => other is TelemetryConnection && other.status == status && other.state == state;

  @override
  int get hashCode => Object.hash(status, state);

  @override
  String toString() => 'TelemetryConnection(${status.name})';
}

/// 1, 2, 4… up to 30 seconds, as CIG's own client does.
Duration telemetryBackoff(int attempt) => Duration(seconds: attempt >= 5 ? 30 : 1 << attempt);

/// Connects and stays connected until cancelled. A refused passphrase ends the
/// stream: only a new passphrase is worth another try.
Stream<TelemetryConnection> keepConnected(
  GameTelemetry source,
  String passphrase, {
  Duration Function(int attempt) backoff = telemetryBackoff,
}) {
  StreamSubscription<LiveState>? frames;
  Timer? retry;
  var attempt = 0;
  late final StreamController<TelemetryConnection> out;

  void connect() {
    void again() {
      retry = Timer(backoff(attempt++), connect);
    }

    frames = source.watch(passphrase).listen(
      (state) {
        attempt = 0;
        out.add(TelemetryConnection(TelemetryStatus.connected, state));
      },
      onError: (Object error) {
        frames?.cancel();
        if (error is! TelemetryFailure) {
          out.addError(error);
          out.close();
          return;
        }
        out.add(TelemetryConnection(switch (error.kind) {
          TelemetryFailureKind.refused => TelemetryStatus.passphraseRefused,
          TelemetryFailureKind.unavailable => TelemetryStatus.notOffered,
          TelemetryFailureKind.frozen => TelemetryStatus.frozen,
        }));
        if (error.kind == TelemetryFailureKind.refused) {
          out.close();
        } else {
          again();
        }
      },
      // The game closed the stream: it is quitting, or restarting the service.
      onDone: () {
        out.add(const TelemetryConnection(TelemetryStatus.notOffered));
        again();
      },
      cancelOnError: true,
    );
  }

  out = StreamController<TelemetryConnection>(
    onListen: () {
      out.add(const TelemetryConnection(TelemetryStatus.connecting));
      connect();
    },
    onCancel: () async {
      retry?.cancel();
      await frames?.cancel();
    },
  );
  return out.stream;
}
