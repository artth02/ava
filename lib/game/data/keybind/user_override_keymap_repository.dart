import '../../domain/entities/keybind.dart';
import '../../domain/repositories/keybind_repository.dart';
import 'human_key_parser.dart';

/// [KeybindRepository] that layers the user's own typed key notation (set in
/// the Commands tab's customize dialog) over [base] — highest priority, above
/// both the bundled defaults and the player's `actionmaps.xml`.
///
/// [overrides] maps a CIG-canonical `bindingId` to a raw string in the same
/// human notation `star_citizen_keybinds.json` uses (e.g. `"Left Alt + N"`),
/// re-parsed via [HumanKeyParser] on every [load]. An override for an action
/// [base] doesn't know about still gets its own entry (`actionMap` empty).
class UserOverrideKeymapRepository implements KeybindRepository {
  UserOverrideKeymapRepository({
    required this.base,
    required this.overrides,
    this.parser = const HumanKeyParser(),
  });

  final KeybindRepository base;
  final Map<String, String> overrides;
  final HumanKeyParser parser;

  List<Keybind> _merged = const <Keybind>[];
  Map<String, Keybind> _byAction = const <String, Keybind>{};

  @override
  Future<void> load() async {
    await base.load();

    final merged = <String, Keybind>{
      for (final b in base.all()) b.action: b,
    };
    for (final entry in overrides.entries) {
      final parsed = parser.parse(entry.value);
      final existing = merged[entry.key];
      merged[entry.key] = Keybind(
        action: entry.key,
        actionMap: existing?.actionMap ?? '',
        device: parsed.device,
        rawInput: entry.value,
        keyTokens: parsed.tokens,
        scancodes: parsed.scancodes,
        holdMs: existing?.holdMs,
      );
    }

    _byAction = merged;
    _merged = merged.values.toList(growable: false);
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
