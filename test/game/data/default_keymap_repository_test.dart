import 'package:ava/core/scancode/scancode_map.dart';
import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

Future<DefaultKeymapRepository> load() async {
  final repo = DefaultKeymapRepository(
    assetKey: 'assets/game/defaults/star_citizen_keybinds.json',
    fromAsset: false,
  );
  await repo.load();
  return repo;
}

void main() {
  test('flattens every category into bindings', () async {
    final repo = await load();
    expect(repo.all().length, greaterThan(40));
    expect(repo.byAction('v_toggle_landing_system')!.rawInput, 'N');
    expect(repo.byAction('v_toggle_landing_system')!.scancodes,
        [ScancodeMap.lookup('n')]);
    expect(repo.byAction('v_toggle_landing_system')!.actionMap,
        'spaceship_movement');
  });

  test('modifier + hold bindings resolve correctly', () async {
    final repo = await load();

    final atc = repo.byAction('v_atc_request')!;
    expect(atc.keyTokens, ['lalt', 'n']);
    expect(atc.isInjectable, isTrue);

    final sd = repo.byAction('v_self_destruct')!;
    expect(sd.keyTokens, ['backspace']);
    expect(sd.holdMs, 1200);
  });

  test('mouse bindings kept, not injectable, no holdMs', () async {
    final repo = await load();
    final fire = repo.byAction('attack1')!;
    expect(fire.device, InputDevice.mouse);
    expect(fire.isInjectable, isFalse);
    expect(fire.holdMs, isNull);
  });

  test('every catalogue bindingId resolves and is injectable', () async {
    final repo = await load();
    for (final spec in kIntentCatalog) {
      for (final bindingId in spec.bindingIds) {
        final b = repo.byAction(bindingId);
        expect(b, isNotNull, reason: 'missing $bindingId');
        expect(b!.isInjectable, isTrue,
            reason: '$bindingId (${b.rawInput}) not injectable');
      }
    }
  });

  test('bracket keys parse', () async {
    final repo = await load();
    final close = repo.byAction('v_close_all_doors')!;
    expect(close.keyTokens, ['rctrl', 'lbracket']);
    expect(close.isInjectable, isTrue);
  });

  test('an empty-string keybind resolves as unbound, not skipped', () {
    final repo = DefaultKeymapRepository(fromAsset: false);
    final binds = repo.parseJson(
      '{"keybinds":{"seat_general":{"v_x":"","v_y":"K"}}}',
    );
    final x = binds.firstWhere((b) => b.action == 'v_x');
    expect(x.isBound, isFalse);
    expect(x.actionMap, 'seat_general');
    expect(binds.any((b) => b.action == 'v_y' && b.isBound), isTrue);
  });

  test('search does LIKE %text% over action and raw input', () async {
    final repo = await load();
    expect(repo.search('v_power').length, greaterThanOrEqualTo(3));
    expect(repo.search('F7').map((b) => b.action),
        contains('v_engineering_assignment_shields_increase'));
  });

  test('rejects malformed json', () {
    final repo = DefaultKeymapRepository(fromAsset: false);
    expect(() => repo.parseJson('{"nope": 1}'),
        throwsA(isA<FormatException>()));
  });
}
