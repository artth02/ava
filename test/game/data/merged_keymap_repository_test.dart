import 'dart:io';

import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/game/data/keybind/merged_keymap_repository.dart';
import 'package:ava/game/data/keybind/xml_keybind_repository.dart';
import 'package:flutter_test/flutter_test.dart';

DefaultKeymapRepository _base() => DefaultKeymapRepository(
      assetKey: 'assets/game/defaults/star_citizen_keybinds.json',
      fromAsset: false,
    );

void main() {
  test('no override -> pure defaults, overrideActive false', () async {
    final repo = MergedKeymapRepository(base: _base());
    await repo.load();
    expect(repo.overrideActive, isFalse);
    expect(repo.byAction('v_toggle_landing_system')!.rawInput, 'N');
  });

  test('player rebind wins over the default for the same action', () async {
    final xml = File('${Directory.systemTemp.path}/ava-test-am.xml')
      ..writeAsStringSync('''
<ActionMaps>
  <ActionProfiles profileName="default">
    <actionmap name="spaceship_movement">
      <action name="v_toggle_landing_system"><rebind input="kb1_lalt+g"/></action>
    </actionmap>
    <actionmap name="spaceship_general">
      <action name="v_custom_thing"><rebind input="kb1_p"/></action>
    </actionmap>
  </ActionProfiles>
</ActionMaps>
''');
    addTearDown(() => xml.deleteSync());

    final repo = MergedKeymapRepository(
      base: _base(),
      playerFile: XmlKeybindRepository(source: xml.path, fromAsset: false),
    );
    await repo.load();

    expect(repo.overrideActive, isTrue);
    expect(repo.byAction('v_toggle_landing_system')!.keyTokens, ['lalt', 'g']);
    // untouched defaults still there
    expect(repo.byAction('v_atc_request')!.keyTokens, ['lalt', 'n']);
    // brand-new action from the player's file is added
    expect(repo.byAction('v_custom_thing')!.keyTokens, ['p']);
  });

  test('unreadable override falls back to defaults', () async {
    final repo = MergedKeymapRepository(
      base: _base(),
      playerFile:
          XmlKeybindRepository(source: '/no/such/file.xml', fromAsset: false),
    );
    await repo.load();
    expect(repo.overrideActive, isFalse);
    expect(repo.byAction('v_toggle_landing_system'), isNotNull);
  });
}
