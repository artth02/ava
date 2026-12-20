import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'last_ship_provider.dart';
import 'live_matcher_provider.dart';
import 'telemetry_providers.dart';
import 'wearing_providers.dart';

/// Keeps the game connection and the log reader going whatever page is open, so
/// a spoken question has something to read. The main panel watches it; both are
/// idle unless "Live data" is on and the game runs.
final liveLinkProvider = Provider<void>((ref) {
  ref.listen(telemetryProvider, (_, next) {
    final ship = next.value?.state?.ship;
    if (ship != null) ref.read(lastShipProvider.notifier).seen(ship);
  });
  ref.listen(wearingProvider, (_, _) {});
  // Loaded ahead, so the first question doesn't wait for it.
  ref.listen(liveTopicMatcherProvider, (_, _) {});
});
