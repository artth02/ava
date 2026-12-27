import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/domain/telemetry/warning_kinds.dart';
import 'app_providers.dart';

/// The warnings that are on. All of them are until the pilot switches one off.
final spokenWarningKindsProvider =
    NotifierProvider<SpokenWarningKinds, Set<WarningKind>>(SpokenWarningKinds.new);

class SpokenWarningKinds extends Notifier<Set<WarningKind>> {
  @override
  Set<WarningKind> build() {
    final off = ref.watch(settingsStoreProvider).spokenWarningsOff.toSet();
    return {
      for (final kind in WarningKind.values)
        if (!off.contains(kind.name)) kind,
    };
  }

  Future<void> set(Iterable<WarningKind> kinds, {required bool on}) async {
    final next = {...state};
    on ? next.addAll(kinds) : next.removeAll(kinds);
    await _save(next);
  }

  Future<void> reset() => _save({...WarningKind.values});

  Future<void> _save(Set<WarningKind> on) async {
    await ref.read(settingsStoreProvider).setSpokenWarningsOff([
      for (final kind in WarningKind.values)
        if (!on.contains(kind)) kind.name,
    ]);
    state = on;
  }
}
