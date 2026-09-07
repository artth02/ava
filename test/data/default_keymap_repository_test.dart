import 'package:ava/core/scancode/scancode_map.dart';
import 'package:ava/data/keybind/default_keymap_repository.dart';
import 'package:ava/domain/entities/keybind.dart';
import 'package:ava/domain/intent_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

Future<DefaultKeymapRepository> load() async {
  final repo = DefaultKeymapRepository(
    assetKey: 'assets/defaults/star_citizen_keybinds.json',
    fromAsset: false,
  );
  await repo.load();
  return repo;
}

void main() {
  test('flattens every category into bindings', () async {
    final repo = await load();
    expect(repo.all().length, greaterThan(40));
    expect(repo.byAction('v_toggle_landing_gear')!.rawInput, 'N');
    expect(repo.byAction('v_toggle_landing_gear')!.scancodes,
        [ScancodeMap.lookup('n')]);
    expect(repo.byAction('v_toggle_landing_gear')!.actionMap,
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

  test('every catalogue bindingId resolves; bound ones are injectable',
      () async {
    final repo = await load();
    // Actions CIG ships with no default key — resolve but stay unbound until
    // the player binds them.
    const defaultUnbound = {'v_open_all_doors', 'v_close_all_doors'};
    for (final spec in kIntentCatalog) {
      final b = repo.byAction(spec.bindingId);
      expect(b, isNotNull, reason: 'missing ${spec.bindingId}');
      if (defaultUnbound.contains(spec.bindingId)) {
        expect(b!.isBound, isFalse, reason: '${spec.bindingId} should be unbound');
      } else {
        expect(b!.isInjectable, isTrue,
            reason: '${spec.bindingId} (${b.rawInput}) not injectable');
      }
    }
  });

  test('an empty-string keybind resolves as unbound, not skipped', () async {
    final repo = await load();
    final d = repo.byAction('v_open_all_doors');
    expect(d, isNotNull);
    expect(d!.isBound, isFalse);
    expect(d.actionMap, 'seat_general');
  });

  test('search does LIKE %text% over action and raw input', () async {
    final repo = await load();
    expect(repo.search('v_power').length, greaterThanOrEqualTo(3));
    expect(repo.search('F7').map((b) => b.action),
        contains('v_power_third_preset'));
  });

  test('rejects malformed json', () {
    final repo = DefaultKeymapRepository(fromAsset: false);
    expect(() => repo.parseJson('{"nope": 1}'),
        throwsA(isA<FormatException>()));
  });
}
