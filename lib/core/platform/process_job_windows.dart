import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

import '../logging/console_log.dart';
import 'process_job.dart';

/// `JOBOBJECT_BASIC_LIMIT_INFORMATION` — only `LimitFlags` is ever set here;
/// every other field stays zero (no CPU/memory/affinity limit, just the kill
/// switch). Not in `package:win32` (it covers window/process APIs far more
/// than job objects), so modelled directly from `winnt.h`.
final class _JobObjectBasicLimitInformation extends Struct {
  @Int64()
  external int perProcessUserTimeLimit;
  @Int64()
  external int perJobUserTimeLimit;
  @Uint32()
  external int limitFlags;
  @IntPtr()
  external int minimumWorkingSetSize;
  @IntPtr()
  external int maximumWorkingSetSize;
  @Uint32()
  external int activeProcessLimit;
  @IntPtr()
  external int affinity;
  @Uint32()
  external int priorityClass;
  @Uint32()
  external int schedulingClass;
}

final class _IoCounters extends Struct {
  @Uint64()
  external int readOperationCount;
  @Uint64()
  external int writeOperationCount;
  @Uint64()
  external int otherOperationCount;
  @Uint64()
  external int readTransferCount;
  @Uint64()
  external int writeTransferCount;
  @Uint64()
  external int otherTransferCount;
}

/// `JOBOBJECT_EXTENDED_LIMIT_INFORMATION`.
final class _JobObjectExtendedLimitInformation extends Struct {
  external _JobObjectBasicLimitInformation basicLimitInformation;
  external _IoCounters ioInfo;
  @IntPtr()
  external int processMemoryLimit;
  @IntPtr()
  external int jobMemoryLimit;
  @IntPtr()
  external int peakProcessMemoryUsed;
  @IntPtr()
  external int peakJobMemoryUsed;
}

const int _kJobObjectLimitKillOnJobClose = 0x2000;

/// A Windows Job Object with `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE` — every
/// process assigned to it dies the instant this app's process handle closes,
/// crash or not, without relying on `main.dart`'s `_killEngines` being
/// reached. One job for the app's lifetime; every spawned engine
/// (`whisper-server`, `llama-server`) is assigned to the same one.
class WindowsProcessJob implements ProcessJob {
  WindowsProcessJob({ConsoleLog? log}) : _log = log {
    if (!Platform.isWindows) {
      throw UnsupportedError('WindowsProcessJob requires Windows');
    }
    _job = _createJob();
  }

  final ConsoleLog? _log;
  HANDLE? _job;

  HANDLE? _createJob() {
    final created = CreateJobObject(null, null);
    if (created.value.address == 0) {
      _log?.warning('CreateJobObject failed (${created.error})');
      return null;
    }

    final info = calloc<_JobObjectExtendedLimitInformation>();
    try {
      info.ref.basicLimitInformation.limitFlags = _kJobObjectLimitKillOnJobClose;
      final set = SetInformationJobObject(
        created.value,
        JobObjectExtendedLimitInformation,
        info.cast(),
        sizeOf<_JobObjectExtendedLimitInformation>(),
      );
      if (!set.value) {
        _log?.warning('SetInformationJobObject failed (${set.error})');
      }
    } finally {
      calloc.free(info);
    }
    return created.value;
  }

  @override
  void assign(int pid) {
    final job = _job;
    if (job == null) return;

    final opened = OpenProcess(
      PROCESS_ACCESS_RIGHTS(PROCESS_TERMINATE | PROCESS_SET_QUOTA),
      false,
      pid,
    );
    if (opened.value.address == 0) {
      _log?.warning('OpenProcess($pid) failed (${opened.error})');
      return;
    }
    try {
      final result = AssignProcessToJobObject(job, opened.value);
      if (!result.value) {
        _log?.warning('AssignProcessToJobObject($pid) failed (${result.error})');
      }
    } finally {
      CloseHandle(opened.value);
    }
  }
}
