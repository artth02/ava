import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

import 'focus_guard.dart';

/// Resolves the foreground window's process image name and compares it to the
/// profile's executable name.
class WindowsFocusGuard implements FocusGuard {
  WindowsFocusGuard() {
    if (!Platform.isWindows) {
      throw UnsupportedError('WindowsFocusGuard requires Windows');
    }
  }

  @override
  String get backend => 'win32 GetForegroundWindow';

  @override
  Future<bool> isForeground(String executableName) async {
    final hwnd = GetForegroundWindow();
    if (hwnd.address == 0) return false;

    final pidPtr = calloc<Uint32>();
    try {
      GetWindowThreadProcessId(hwnd, pidPtr);
      final pid = pidPtr.value;
      if (pid == 0) return false;

      final handle =
          OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid);
      if (handle.value.address == 0) return false;

      const cap = 512;
      final sizePtr = calloc<Uint32>()..value = cap;
      final buf = PWSTR(calloc<Uint16>(cap + 1).cast<Utf16>());
      try {
        final ok = QueryFullProcessImageName(
          handle.value,
          PROCESS_NAME_WIN32,
          buf,
          sizePtr,
        );
        if (!ok.value) return false;
        final image =
            buf.toDartString().split(RegExp(r'[\\/]')).last.toLowerCase();
        return image == executableName.toLowerCase();
      } finally {
        calloc.free(buf);
        calloc.free(sizePtr);
        CloseHandle(handle.value);
      }
    } finally {
      calloc.free(pidPtr);
    }
  }
}
