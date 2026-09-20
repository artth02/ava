import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/game/data/keybind/user_override_keymap_repository.dart';
import 'package:flutter_test/flutter_test.dart';

DefaultKeymapRepository _base() => DefaultKeymapRepository(
      assetKey: 'assets/game/defaults/star_citizen_keybinds.json',
      fromAsset: false,
    );

void main() {
  test('no overrides -> pass-through to base', () async {
    final repo = UserOverrideKeymapRepository(base: _base(), overrides: const {});
    await repo.load();
    expect(repo.byAction('v_toggle_landing_system')!.rawInput, 'N');
  });

  test('override on an existing action replaces tokens, keeps actionMap', () async {
    final base = _base();
    await base.load();
    final baseActionMap = base.byAction('v_toggle_landing_system')!.actionMap;

    final repo = UserOverrideKeymapRepository(
      base: _base(),
      overrides: const {'v_toggle_landing_system': 'Left Alt + G'},
    );
    await repo.load();

    final bind = repo.byAction('v_toggle_landing_system')!;
    expect(bind.rawInput, 'Left Alt + G');
    expect(bind.keyTokens, ['lalt', 'g']);
    expect(bind.isInjectable, isTrue);
    expect(bind.actionMap, baseActionMap);
    // untouched defaults still there
    expect(repo.byAction('v_atc_request')!.keyTokens, ['lalt', 'n']);
  });

  test('unparseable override yields a non-injectable binding', () async {
    final repo = UserOverrideKeymapRepository(
      base: _base(),
      overrides: const {'v_toggle_landing_system': 'Mouse Wheel Up'},
    );
    await repo.load();

    final bind = repo.byAction('v_toggle_landing_system')!;
    expect(bind.isInjectable, isFalse);
    expect(bind.rawInput, 'Mouse Wheel Up');
  });

  test('override for an action base does not have is still added', () async {
    final repo = UserOverrideKeymapRepository(
      base: _base(),
      overrides: const {'v_custom_unmapped_action': 'F9'},
    );
    await repo.load();

    final bind = repo.byAction('v_custom_unmapped_action')!;
    expect(bind.keyTokens, ['f9']);
    expect(bind.actionMap, '');
  });
}
