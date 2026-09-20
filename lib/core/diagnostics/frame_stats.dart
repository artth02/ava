import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Opt-in diagnostic: prints how many frames the app presented in each second.
///
///     flutter run -d windows --dart-define=AVA_FRAME_STATS=true
///
/// An idle window should read `0 fps`. Every frame the app presents while it has
/// focus is work for the GPU and the compositor, and on some display setups a
/// steady stream of presents from the focused window makes the *other* windows
/// flicker — so anything that keeps the counter above zero at rest is a bug.
class FrameStats {
  const FrameStats._();

  static const bool enabled = bool.fromEnvironment('AVA_FRAME_STATS');

  static var _frames = 0;
  static Timer? _timer;

  /// Starts the counter when `AVA_FRAME_STATS` is set; otherwise does nothing.
  static void startIfEnabled() {
    if (!enabled || _timer != null) return;
    SchedulerBinding.instance.addTimingsCallback((timings) {
      _frames += timings.length;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      debugPrint('[frame-stats] $_frames fps');
      _frames = 0;
    });
  }
}
