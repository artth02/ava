import 'package:ava/core/platform/hold_key.dart';
import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:ava/game/domain/key_conflicts.dart';
import 'package:flutter_test/flutter_test.dart';

HoldKey _k(String token) => HoldKey(token: token, label: token);

void main() {
  test('the default talk key is free in the default keybindings', () async {
    final repo = DefaultKeymapRepository(
        assetKey: 'assets/game/defaults/star_citizen_keybinds.json', fromAsset: false);
    await repo.load();
    expect(bindingsUsing(HoldKey.period, repo.all()), isEmpty);
    expect(bindingsUsing(_k('n'), repo.all()), contains('Toggle landing gear'));
    expect(bindingsUsing(_k('mouse3'), repo.all()), isNotEmpty);
    expect(bindingsUsing(_k('mouse4'), repo.all()), isEmpty);
  });

  test('the key alone comes before combinations, each name once', () {
    const combo = Keybind(action: 'v_some_combo', rawInput: 'lalt+h', keyTokens: ['lalt', 'h']);
    const alone = Keybind(action: 'v_some_key', rawInput: 'h', keyTokens: ['h']);
    expect(bindingsUsing(_k('h'), [combo, alone, alone]), ['Some key', 'Some combo']);
  });

  test("a player's side button, and not a longer number", () {
    Keybind mo(String raw) =>
        Keybind(action: 'v_x', device: InputDevice.mouse, rawInput: raw);
    expect(bindingsUsing(_k('mouse4'), [mo('mo1_mouse4')]), ['X']);
    expect(bindingsUsing(_k('mouse4'), [mo('mo1_mouse5'), mo('mo1_mouse40')]), isEmpty);
  });
}
