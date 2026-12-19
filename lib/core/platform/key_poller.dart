import 'dart:async';

/// Turns "is it down right now?" into press and release events.
class KeyPoller {
  KeyPoller({this.interval = const Duration(milliseconds: 15)});

  final Duration interval;
  final _controller = StreamController<bool>.broadcast(sync: true);
  Timer? _timer;
  bool _down = false;

  Stream<bool> get changes => _controller.stream;
  bool get isRunning => _timer != null;

  /// Asks [isDown] every [interval]. A key down at the start is waited out: it
  /// was pressed for something else (choosing it in the settings).
  void start(bool Function() isDown) {
    stop();
    var waitForRelease = isDown();
    _timer = Timer.periodic(interval, (_) {
      final down = isDown();
      if (waitForRelease) {
        waitForRelease = down;
        return;
      }
      _set(down);
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _set(false);
  }

  Future<void> dispose() {
    stop();
    return _controller.close();
  }

  void _set(bool down) {
    if (down == _down) return;
    _down = down;
    if (!_controller.isClosed) _controller.add(down);
  }
}
