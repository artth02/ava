import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import 'game_process_detector.dart';

const int _th32csSnapProcess = 0x2;
const int _invalidHandle = -1;

/// `PROCESSENTRY32W` — only `szExeFile` is read; the rest exists for layout.
final class _ProcessEntry32 extends Struct {
  @Uint32()
  external int dwSize;
  @Uint32()
  external int cntUsage;
  @Uint32()
  external int th32ProcessID;
  @IntPtr()
  external int th32DefaultHeapID;
  @Uint32()
  external int th32ModuleID;
  @Uint32()
  external int cntThreads;
  @Uint32()
  external int th32ParentProcessID;
  @Int32()
  external int pcPriClassBase;
  @Uint32()
  external int dwFlags;
  @Array(260)
  external Array<Uint16> szExeFile;
}

typedef _SnapshotC = IntPtr Function(Uint32 flags, Uint32 pid);
typedef _SnapshotDart = int Function(int flags, int pid);
typedef _EntryC = Int32 Function(IntPtr snap, Pointer<_ProcessEntry32> entry);
typedef _EntryDart = int Function(int snap, Pointer<_ProcessEntry32> entry);
typedef _CloseC = Int32 Function(IntPtr handle);
typedef _CloseDart = int Function(int handle);

/// Walks the Toolhelp process snapshot. Needs no per-process handle, so it
/// still sees a game whose handles anti-cheat has locked down.
class WindowsGameProcessDetector implements GameProcessDetector {
  WindowsGameProcessDetector() {
    if (!Platform.isWindows) {
      throw UnsupportedError('WindowsGameProcessDetector requires Windows');
    }
    final k32 = DynamicLibrary.open('kernel32.dll');
    _snapshot =
        k32.lookupFunction<_SnapshotC, _SnapshotDart>('CreateToolhelp32Snapshot');
    _first = k32.lookupFunction<_EntryC, _EntryDart>('Process32FirstW');
    _next = k32.lookupFunction<_EntryC, _EntryDart>('Process32NextW');
    _close = k32.lookupFunction<_CloseC, _CloseDart>('CloseHandle');
  }

  late final _SnapshotDart _snapshot;
  late final _EntryDart _first;
  late final _EntryDart _next;
  late final _CloseDart _close;

  @override
  String get backend => 'win32 Toolhelp32 process snapshot';

  @override
  Future<bool> isRunning(String executableName) async {
    final wanted = executableName.toLowerCase();
    final snap = _snapshot(_th32csSnapProcess, 0);
    if (snap == _invalidHandle) {
      throw OSError('CreateToolhelp32Snapshot failed');
    }
    final entry = calloc<_ProcessEntry32>();
    try {
      entry.ref.dwSize = sizeOf<_ProcessEntry32>();
      var ok = _first(snap, entry) != 0;
      while (ok) {
        if (_exeName(entry.ref).toLowerCase() == wanted) return true;
        ok = _next(snap, entry) != 0;
      }
      return false;
    } finally {
      calloc.free(entry);
      _close(snap);
    }
  }

  String _exeName(_ProcessEntry32 e) {
    final units = <int>[];
    for (var i = 0; i < 260; i++) {
      final c = e.szExeFile[i];
      if (c == 0) break;
      units.add(c);
    }
    return String.fromCharCodes(units);
  }
}
