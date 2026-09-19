import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

import 'focus_guard.dart';

/// Resolves the foreground window's process image name and compares it to the
/// profile's executable name. Anti-cheat (EAC) can strip the handle rights we
/// need to read the game's image path, so when that fails it falls back to the
/// window title — a title with spaces/punctuation removed must equal the exe
/// stem ("Star Citizen" ↔ `StarCitizen.exe`).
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

    final image = _imageName(hwnd);
    if (image != null) return image == executableName.toLowerCase();
    return _titleMatches(hwnd, executableName);
  }

  /// Lower-cased image file name, or null when the process can't be queried.
  String? _imageName(HWND hwnd) {
    final pidPtr = calloc<Uint32>();
    try {
      GetWindowThreadProcessId(hwnd, pidPtr);
      final pid = pidPtr.value;
      if (pid == 0) return null;

      final handle =
          OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid);
      if (handle.value.address == 0) return null;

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
        if (!ok.value) return null;
        return buf.toDartString().split(RegExp(r'[\\/]')).last.toLowerCase();
      } finally {
        calloc.free(buf);
        calloc.free(sizePtr);
        CloseHandle(handle.value);
      }
    } finally {
      calloc.free(pidPtr);
    }
  }

  bool _titleMatches(HWND hwnd, String executableName) {
    const cap = 256;
    final buf = PWSTR(calloc<Uint16>(cap + 1).cast<Utf16>());
    try {
      final len = GetWindowText(hwnd, buf, cap).value;
      if (len <= 0) return false;
      String squash(String s) =>
          s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      final stem = executableName.replaceFirst(RegExp(r'\.exe$', caseSensitive: false), '');
      return squash(buf.toDartString()) == squash(stem);
    } finally {
      calloc.free(buf);
    }
  }
}
