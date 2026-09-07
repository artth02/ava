import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

import '../logging/console_log.dart';
import '../scancode/scancode_map.dart';
import 'input_injector.dart';

/// ADR-05 implementation: raw Set-1 scancodes via Win32 `SendInput`.
///
/// One `INPUT` event per key transition. Modifier chords are emitted as
/// separate down events (in order) then up events (reversed), with the latch
/// held in between. Extended keys set `KEYEVENTF_EXTENDEDKEY`.
class WindowsInputInjector implements InputInjector {
  WindowsInputInjector({this.log}) {
    if (!Platform.isWindows) {
      throw UnsupportedError('WindowsInputInjector requires Windows');
    }
  }

  final ConsoleLog? log;

  @override
  String get backend => 'win32 SendInput (KEYEVENTF_SCANCODE)';

  @override
  Future<void> tapChord(
    List<int> scancodes, {
    Duration latch = const Duration(milliseconds: 100),
  }) async {
    for (final code in scancodes) {
      _send(code, keyUp: false);
    }
    await Future<void>.delayed(latch);
    for (final code in scancodes.reversed) {
      _send(code, keyUp: true);
    }
    log?.inject(
      'SendInput ${scancodes.length} key(s), latch ${latch.inMilliseconds}ms',
    );
  }

  void _send(int code, {required bool keyUp}) {
    final input = calloc<INPUT>();
    try {
      input.ref.type = INPUT_KEYBOARD;
      final ki = input.ref.Anonymous.ki
        ..wScan = rawScancode(code)
        ..time = 0
        ..dwExtraInfo = 0;

      var flags = KEYEVENTF_SCANCODE;
      if (isExtendedScancode(code)) flags |= KEYEVENTF_EXTENDEDKEY;
      if (keyUp) flags |= KEYEVENTF_KEYUP;
      ki.dwFlags = flags;

      final result = SendInput(1, input, sizeOf<INPUT>());
      if (result.value != 1) {
        throw OSError('SendInput rejected event (win32 ${result.error})');
      }
    } finally {
      calloc.free(input);
    }
  }
}
