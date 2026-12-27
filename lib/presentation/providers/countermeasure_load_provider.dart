import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/domain/telemetry/game_telemetry.dart';
import 'telemetry_providers.dart';

/// What counts as a full load of flares and noise in the ship boarded: the game
/// reports how many are left, never how many it takes.
typedef CountermeasureLoad = ({String ship, int flares, int noise});

/// The most seen since boarding. Memory only, like the last ship.
class CountermeasureLoadNotifier extends Notifier<CountermeasureLoad?> {
  @override
  CountermeasureLoad? build() {
    ref.watch(telemetryEnabledProvider);
    return null;
  }

  /// [ship] is null once the pilot is out of it.
  void seen(LiveShip? ship) {
    if (ship == null) {
      state = null;
      return;
    }
    final held = state?.ship == ship.className ? state : null;
    state = (
      ship: ship.className,
      flares: math.max(held?.flares ?? 0, ship.flares ?? 0),
      noise: math.max(held?.noise ?? 0, ship.noise ?? 0),
    );
  }
}

final countermeasureLoadProvider =
    NotifierProvider<CountermeasureLoadNotifier, CountermeasureLoad?>(CountermeasureLoadNotifier.new);
