import 'dart:async';
import 'dart:io';

/// Polls a file's modification time and fires [onChanged] when it moves.
///
/// A poll (vs `File.watch`) because Star Citizen rewrites `actionmaps.xml` with
/// atomic replace on some platforms, which `File.watch` misses, and because the
/// watch APIs are flaky on Windows for single files.
class KeymapWatcher {
  KeymapWatcher({
    this.interval = const Duration(seconds: 3),
  });

  final Duration interval;

  Timer? _timer;
  String? _path;
  DateTime? _lastModified;
  void Function()? _onChanged;

  bool get isWatching => _timer != null;
  String? get path => _path;

  /// Watch [path]. Replaces any current watch. [onChanged] fires on later
  /// edits, not for the initial state.
  void watch(String path, void Function() onChanged) {
    stop();
    _path = path;
    _onChanged = onChanged;
    _lastModified = _statModified(path);
    _timer = Timer.periodic(interval, (_) => _tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _path = null;
    _onChanged = null;
    _lastModified = null;
  }

  void _tick() {
    final path = _path;
    if (path == null) return;
    final now = _statModified(path);
    if (now == null) return;
    if (_lastModified == null || now.isAfter(_lastModified!)) {
      _lastModified = now;
      _onChanged?.call();
    }
  }

  DateTime? _statModified(String path) {
    try {
      final f = File(path);
      return f.existsSync() ? f.statSync().modified : null;
    } catch (_) {
      return null;
    }
  }
}
