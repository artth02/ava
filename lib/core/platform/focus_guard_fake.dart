import 'focus_guard.dart';

/// Dev / non-Windows guard. Reports whatever [allow] is set to (default: open)
/// so the pipeline runs on macOS. Flip [allow] in tests to assert gating.
class FakeFocusGuard implements FocusGuard {
  FakeFocusGuard({this.allow = true});

  bool allow;

  @override
  String get backend => 'fake (always ${allow ? 'foreground' : 'blocked'})';

  @override
  Future<bool> isForeground(String executableName) async => allow;
}
