import 'dart:io';

import 'package:win32/win32.dart';

import '../scancode/scancode_map.dart';
import 'global_hotkey_hook.dart';
import 'hold_key.dart';
import 'key_poller.dart';

/// Reads the key's state with `GetAsyncKeyState` while push to talk is on.
///
/// Not a `WH_KEYBOARD_LL` hook: Windows runs every key press of every program,
/// the game's included, through such a hook and waits for it, so a busy A.V.A
/// would delay the pilot's controls. Reading the state touches no one else's
/// input.
class WindowsGlobalHotkeyHook implements GlobalHotkeyHook {
  WindowsGlobalHotkeyHook() {
    if (!Platform.isWindows) {
      throw UnsupportedError('WindowsGlobalHotkeyHook requires Windows');
    }
  }

  final _poller = KeyPoller();

  @override
  Stream<bool> get pressed => _poller.changes;

  @override
  bool get isRunning => _poller.isRunning;

  @override
  Future<void> start(HoldKey key) async {
    final vk = virtualKeyOf(key);
    _poller.start(() => GetAsyncKeyState(vk) & 0x8000 != 0);
  }

  @override
  Future<void> stop() async => _poller.stop();

  @override
  Future<void> dispose() => _poller.dispose();

  /// The virtual key [key] is under the keyboard layout in use. Throws
  /// [StateError] when the layout has none.
  static int virtualKeyOf(HoldKey key) {
    final fixed = _fixed[key.token];
    if (fixed != null) return fixed;
    final code = ScancodeMap.lookup(key.token)!;
    final scan = isExtendedScancode(code) ? 0xE000 | rawScancode(code) : code;
    final vk = MapVirtualKey(scan, MAPVK_VSC_TO_VK_EX);
    if (vk == 0) throw StateError('No virtual key for ${key.token}');
    return vk;
  }

  /// Mouse buttons have no scancode, and the keypad's digits share theirs with
  /// the arrows and the navigation keys.
  static const _fixed = <String, int>{
    'mouse3': 0x04,
    'mouse4': 0x05,
    'mouse5': 0x06,
    'np_0': 0x60, 'np_1': 0x61, 'np_2': 0x62, 'np_3': 0x63, 'np_4': 0x64,
    'np_5': 0x65, 'np_6': 0x66, 'np_7': 0x67, 'np_8': 0x68, 'np_9': 0x69,
    'np_multiply': 0x6A, 'np_add': 0x6B, 'np_subtract': 0x6D,
    'np_period': 0x6E, 'np_divide': 0x6F,
  };
}
