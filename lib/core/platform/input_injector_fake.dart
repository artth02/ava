import '../logging/console_log.dart';
import '../scancode/scancode_map.dart';
import 'input_injector.dart';

/// Non-Windows / dev implementation: emits the exact keydown/keyup sequence to
/// the console instead of touching the OS. Lets the full pipeline be exercised
/// and asserted on macOS.
class FakeInputInjector implements InputInjector {
  FakeInputInjector({this.log});

  final ConsoleLog? log;

  /// Recorded events, for test assertions. `+0x1E` = down, `-0x1E` = up.
  final List<String> events = <String>[];

  @override
  String get backend => 'fake (console)';

  @override
  Future<void> tapChord(
    List<int> scancodes, {
    Duration latch = const Duration(milliseconds: 100),
  }) async {
    for (final code in scancodes) {
      _emit('+', code);
    }
    await Future<void>.delayed(latch);
    for (final code in scancodes.reversed) {
      _emit('-', code);
    }
    log?.inject(
      'FAKE latch ${latch.inMilliseconds}ms  '
      '[${scancodes.map(_fmt).join(' ')}]',
    );
  }

  void _emit(String dir, int code) {
    final token = '$dir${_fmt(code)}';
    events.add(token);
  }

  String _fmt(int code) {
    final raw = rawScancode(code).toRadixString(16).padLeft(2, '0');
    return isExtendedScancode(code) ? 'E0:$raw' : raw;
  }
}
