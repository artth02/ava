import 'process_job.dart';

/// Dev / non-Windows job — records what it was asked to assign instead of
/// actually doing anything (Job Objects are a Windows-only concept).
class FakeProcessJob implements ProcessJob {
  final List<int> assignedPids = [];

  @override
  void assign(int pid) => assignedPids.add(pid);
}
