import 'dart:async';

import 'package:grpc/grpc.dart';

import '../../domain/telemetry/game_telemetry.dart';
import 'live_state_mapper.dart';
import 'proto/sc/game/telemetry/v1/api.pbgrpc.dart';

/// How long the frame number may stand still before the game counts as frozen.
const Duration kTelemetryFrozenAfter = Duration(seconds: 5);

TelemetryFailure telemetryFailureOf(GrpcError error) => TelemetryFailure(
      error.code == StatusCode.unauthenticated ? TelemetryFailureKind.refused : TelemetryFailureKind.unavailable,
      error.codeName,
    );

/// CIG's service on this PC. Calls `TelemetryStream` only.
class GrpcGameTelemetry implements GameTelemetry {
  const GrpcGameTelemetry({this.port = 2942});

  final int port;

  @override
  Stream<LiveState> watch(String passphrase) {
    // This PC only: there is deliberately no host option.
    final channel = ClientChannel(
      '127.0.0.1',
      port: port,
      options: const ChannelOptions(
        credentials: ChannelCredentials.insecure(),
        connectTimeout: Duration(seconds: 5),
      ),
    );
    StreamSubscription<LiveState>? frames;
    late final StreamController<LiveState> out;

    void fail(TelemetryFailure failure) {
      if (!out.isClosed) out.addError(failure);
    }

    out = StreamController<LiveState>(
      onListen: () {
        var sequence = '';
        final mapper = LiveStateMapper();
        frames = GameTelemetryServiceClient(channel)
            .telemetryStream(
              TelemetryStreamRequest(),
              options: CallOptions(metadata: {'authorization': 'Bearer $passphrase'}),
            )
            // A repeated number is the same frame again.
            .where((frame) {
              final next = '${frame.header.sequence}';
              final fresh = next != sequence;
              sequence = next;
              return fresh;
            })
            .timeout(kTelemetryFrozenAfter)
            .map(mapper.map)
            .distinct()
            .listen(
              out.add,
              onError: (Object e) => fail(switch (e) {
                GrpcError() => telemetryFailureOf(e),
                TimeoutException() => const TelemetryFailure(TelemetryFailureKind.frozen),
                _ => TelemetryFailure(TelemetryFailureKind.unavailable, '${e.runtimeType}'),
              }),
              onDone: out.close,
            );
      },
      onCancel: () async {
        await frames?.cancel();
        await channel.terminate();
      },
    );
    return out.stream;
  }
}
