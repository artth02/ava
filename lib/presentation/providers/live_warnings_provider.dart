import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/domain/telemetry/game_telemetry.dart';
import 'telemetry_providers.dart';

/// How long a warning stays after the game stops showing it: the proximity lamp
/// goes on and off several times a second near the ground.
const Duration kWarningHold = Duration(seconds: 3);

final liveWarningsProvider =
    NotifierProvider.autoDispose<LiveWarnings, Set<LiveWarning>>(LiveWarnings.new);

class LiveWarnings extends Notifier<Set<LiveWarning>> {
  final Map<LiveWarning, Timer> _leaving = {};

  @override
  Set<LiveWarning> build() {
    ref.onDispose(() {
      for (final timer in _leaving.values) {
        timer.cancel();
      }
      _leaving.clear();
    });
    ref.listen(telemetryProvider, (_, next) => _update(next.value?.state?.warnings ?? const {}));
    return {...?ref.read(telemetryProvider).value?.state?.warnings};
  }

  void _update(Set<LiveWarning> lit) {
    for (final warning in lit) {
      _leaving.remove(warning)?.cancel();
    }
    for (final warning in state.difference(lit)) {
      _leaving[warning] ??= Timer(kWarningHold, () {
        _leaving.remove(warning);
        state = {...state}..remove(warning);
      });
    }
    if (!state.containsAll(lit)) state = {...state, ...lit};
  }
}
