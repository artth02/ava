import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/domain/telemetry/game_telemetry.dart';
import 'telemetry_providers.dart';

typedef LastShip = ({LiveShip ship, DateTime at});

/// The ship the pilot was last in, so it can be asked about from outside it.
/// Memory only: gone when A.V.A closes or "Live data" is switched.
class LastShipNotifier extends Notifier<LastShip?> {
  @override
  LastShip? build() {
    ref.watch(telemetryEnabledProvider);
    return null;
  }

  void seen(LiveShip ship) => state = (ship: ship, at: DateTime.now());
}

final lastShipProvider = NotifierProvider<LastShipNotifier, LastShip?>(LastShipNotifier.new);
