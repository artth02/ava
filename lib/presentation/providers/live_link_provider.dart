import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'countermeasure_load_provider.dart';
import 'last_ship_provider.dart';
import 'live_matcher_provider.dart';
import 'spoken_warnings_provider.dart';
import 'telemetry_providers.dart';
import 'wearing_providers.dart';

/// Keeps the game connection and the log reader going whatever page is open, so
/// a spoken question has something to read. The main panel watches it; both are
/// idle unless "Live data" is on and the game runs.
final liveLinkProvider = Provider<void>((ref) {
  ref.listen(telemetryProvider, (_, next) {
    final state = next.value?.state;
    // No frame says nothing about whether the pilot is still aboard.
    if (state == null) return;
    final ship = state.ship;
    if (ship != null) ref.read(lastShipProvider.notifier).seen(ship);
    ref.read(countermeasureLoadProvider.notifier).seen(ship);
    watchForWarnings(ref, state);
  });
  ref.listen(warningAnnouncerProvider, (_, _) {});
  ref.listen(wearingProvider, (_, _) {});
  // Loaded ahead, so the first question doesn't wait for it.
  ref.listen(liveTopicMatcherProvider, (_, _) {});
});
