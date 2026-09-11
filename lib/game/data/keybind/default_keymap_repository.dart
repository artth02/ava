import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

import '../../../core/logging/console_log.dart';
import '../../domain/entities/keybind.dart';
import '../../domain/repositories/keybind_repository.dart';
import 'human_key_parser.dart';

/// [KeybindRepository] backed by the bundled default keymap
/// (`assets/game/defaults/star_citizen_keybinds.json`).
///
/// Flattens `keybinds.<category>.<action>` into [Keybind]s where
/// [Keybind.action] is the flat action id (e.g. `landing_gear_toggle`) and
/// [Keybind.actionMap] is the category. This is the baseline the future
/// `actionmaps.xml` merge will override.
class DefaultKeymapRepository implements KeybindRepository {
  DefaultKeymapRepository({
    this.assetKey = 'assets/game/defaults/star_citizen_keybinds.json',
    this.fromAsset = true,
    this.log,
    HumanKeyParser? parser,
    int holdMs = 1200,
  })  : _parser = parser ?? const HumanKeyParser(),
        _holdMs = holdMs;

  final String assetKey;

  /// When false, [assetKey] is read as a filesystem path (tests).
  final bool fromAsset;
  final ConsoleLog? log;
  final HumanKeyParser _parser;
  final int _holdMs;

  List<Keybind> _binds = const <Keybind>[];
  Map<String, Keybind> _byAction = const <String, Keybind>{};

  @override
  Future<void> load() async {
    final raw = fromAsset
        ? await rootBundle.loadString(assetKey)
        : await File(assetKey).readAsString();
    _binds = parseJson(raw);
    _byAction = <String, Keybind>{for (final b in _binds) b.action: b};

    final injectable = _binds.where((b) => b.isInjectable).length;
    log?.success(
      'Loaded ${_binds.length} default bindings ($injectable injectable)',
    );
  }

  /// Exposed for tests (no rootBundle).
  List<Keybind> parseJson(String jsonStr) {
    final root = jsonDecode(jsonStr) as Map<String, dynamic>;
    final groups = root['keybinds'];
    if (groups is! Map<String, dynamic>) {
      throw const FormatException('keymap JSON missing "keybinds" object');
    }

    final out = <Keybind>[];
    groups.forEach((category, actions) {
      if (actions is! Map<String, dynamic>) return;
      actions.forEach((action, value) {
        if (value is! String) return;
        // "" = the action exists in CIG's profile but has no default key. Keep
        // it as an unbound Keybind so a voice command resolves to it and
        // reports "unbound" rather than "unknown intent".
        if (value.trim().isEmpty) {
          out.add(Keybind(action: action, actionMap: category));
          return;
        }
        final p = _parser.parse(value);
        out.add(
          Keybind(
            action: action,
            actionMap: category,
            device: p.device,
            rawInput: value,
            keyTokens: p.tokens,
            scancodes: p.scancodes,
            holdMs: p.isHold && p.isInjectable ? _holdMs : null,
          ),
        );
      });
    });
    if (out.isEmpty) {
      throw const FormatException('keymap JSON produced no bindings');
    }
    return out;
  }

  @override
  List<Keybind> all() => List<Keybind>.unmodifiable(_binds);

  @override
  Keybind? byAction(String action) => _byAction[action];

  @override
  List<Keybind> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all();
    return _binds
        .where((b) =>
            b.action.toLowerCase().contains(q) ||
            b.rawInput.toLowerCase().contains(q) ||
            b.actionMap.toLowerCase().contains(q))
        .toList(growable: false);
  }
}
