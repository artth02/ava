import 'game_process_detector.dart';

/// Dev / non-Windows detector. Reports whatever [running] is set to so the UI
/// can be exercised on macOS and asserted on in tests.
class FakeGameProcessDetector implements GameProcessDetector {
  FakeGameProcessDetector({this.running = false});

  bool running;

  @override
  String get backend => 'fake (${running ? 'running' : 'not running'})';

  @override
  Future<bool> isRunning(String executableName) async => running;
}
