import 'dart:async';

import 'spoken_warnings.dart';

/// Says what [WarningWatch] raises: urgent lines at once, the rest once nobody
/// is talking. Several together are one line, worst first.
class WarningAnnouncer {
  WarningAnnouncer({
    required this.watch,
    required this.say,
    required this.busy,
    this.retry = _retry,
    this.themed,
  });

  /// A persona's wording of a warning, or null to say the standard line.
  final String? Function(SpokenWarning warning)? themed;

  static const _retry = Duration(milliseconds: 500);

  final WarningWatch watch;
  final void Function(String line) say;

  /// The pilot or A.V.A is talking.
  final bool Function() busy;
  final Duration retry;

  final List<SpokenWarning> _waiting = [];
  Timer? _timer;

  void announce(List<SpokenWarning> due) {
    final urgent = [for (final w in due) if (w.urgent) w];
    for (final warning in due) {
      _waiting.removeWhere((w) => w.key == warning.key);
      if (!warning.urgent) _waiting.add(warning);
    }
    if (urgent.isNotEmpty) say(_line(urgent));
    // Not straight after an urgent line: it would cut it off.
    if (urgent.isEmpty) {
      _flush();
    } else {
      _schedule();
    }
  }

  void reset() {
    _timer?.cancel();
    _timer = null;
    _waiting.clear();
    watch.reset();
  }

  void _flush() {
    _timer?.cancel();
    _timer = null;
    // What has passed meanwhile is no longer worth saying.
    _waiting.removeWhere((w) => !watch.holds(w.key));
    if (_waiting.isEmpty) return;
    if (busy()) {
      _schedule();
      return;
    }
    final line = _line(_waiting);
    _waiting.clear();
    say(line);
  }

  void _schedule() {
    if (_waiting.isNotEmpty) _timer ??= Timer(retry, _flush);
  }

  String _line(List<SpokenWarning> warnings) => ([...warnings]..sort((a, b) => a.key.index - b.key.index))
      .map((w) => themed?.call(w) ?? w.line)
      .join(' ');
}
