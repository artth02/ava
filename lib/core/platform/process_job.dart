/// Ties a spawned child process's lifetime to this app's, so it can never
/// outlive a crash — see `WindowsProcessJob` for how.
abstract interface class ProcessJob {
  /// Best-effort; a failure is logged (by the implementation), never thrown —
  /// a child engine surviving a crash is a far smaller problem than this call
  /// itself crashing startup.
  void assign(int pid);
}
