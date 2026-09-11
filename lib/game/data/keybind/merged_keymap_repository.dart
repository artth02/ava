import '../../../core/logging/console_log.dart';
import '../../domain/entities/keybind.dart';
import '../../domain/repositories/keybind_repository.dart';

/// [KeybindRepository] that layers a player's `actionmaps.xml` over the bundled
/// defaults.
///
/// [base] is always loaded (the CIG default profile). [override], when present,
/// is the player's exported/live file — it only lists actions they changed, so
/// the merge is "override wins per action name, base fills the rest". If
/// [override] fails to load, the repo runs on [base] alone and logs why.
class MergedKeymapRepository implements KeybindRepository {
  MergedKeymapRepository({
    required this.base,
    this.playerFile,
    this.log,
  });

  final KeybindRepository base;
  final KeybindRepository? playerFile;
  final ConsoleLog? log;

  List<Keybind> _merged = const <Keybind>[];
  Map<String, Keybind> _byAction = const <String, Keybind>{};

  /// True when a player override actually contributed bindings.
  bool overrideActive = false;

  @override
  Future<void> load() async {
    await base.load();

    List<Keybind> overrideBinds = const [];
    final pf = playerFile;
    if (pf != null) {
      try {
        await pf.load();
        overrideBinds = pf.all();
      } catch (e) {
        log?.warning('Custom bindings ignored — $e');
      }
    }

    final merged = <String, Keybind>{
      for (final b in base.all()) b.action: b,
    };
    var replaced = 0;
    var added = 0;
    for (final b in overrideBinds) {
      if (merged.containsKey(b.action)) {
        replaced++;
      } else {
        added++;
      }
      merged[b.action] = b;
    }

    overrideActive = replaced + added > 0;
    _byAction = merged;
    _merged = merged.values.toList(growable: false);

    final injectable = _merged.where((b) => b.isInjectable).length;
    if (overrideActive) {
      log?.success(
        'Keymap: ${_merged.length} bindings — $replaced overridden, $added '
        'added from your file ($injectable injectable)',
      );
    } else {
      log?.success(
        'Keymap: ${_merged.length} default bindings ($injectable injectable)',
      );
    }
  }

  @override
  List<Keybind> all() => List<Keybind>.unmodifiable(_merged);

  @override
  Keybind? byAction(String scBinding) => _byAction[scBinding];

  @override
  List<Keybind> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all();
    return _merged
        .where((b) =>
            b.action.toLowerCase().contains(q) ||
            b.rawInput.toLowerCase().contains(q) ||
            b.actionMap.toLowerCase().contains(q))
        .toList(growable: false);
  }
}
