import 'package:ava/game/domain/loadout/personal_loadout.dart';
import 'package:ava/game/domain/telemetry/worn_gear.dart';
import 'package:flutter_test/flutter_test.dart';

const _login = '<t> [Notice] <AccountLoginCharacterStatus_Character> Character: createdAt 1 - updatedAt 2 - '
    'geid 9 - accountId 8 - name Tester - state STATE_CURRENT';

String _attach(String className, String id, String port, {String who = 'Tester', String status = 'persistent'}) =>
    '<t> [Notice] <AttachmentReceived> Player[$who] Attachment[${className}_$id, $className, $id] '
    'Status[$status] Port[$port] Elapsed[0.1]';

String _store(String className, String id, {String who = 'Tester'}) =>
    "<t> [Notice] <StoreItem> Request[1] store '${className}_$id' [$id] by '$who' [9] "
    'To Inventory[INVALID] Class[$className]';

WornGear _read(List<String> lines) {
  final reader = WornGearReader();
  lines.forEach(reader.add);
  return reader.worn;
}

void main() {
  test('a piece is worn when attached and taken off when stored', () {
    expect(
      _read([
        _login,
        _attach('suit', '1', 'Armor_Undersuit'),
        _attach('helm', '2', 'Armor_Helmet'),
        _attach('core', '3', 'Armor_Torso'),
        _store('helm', '2'),
      ]),
      {BodySlot.undersuit: 'suit', BodySlot.helmet: null, BodySlot.core: 'core'},
    );
  });

  test("another player's gear and the placeholder while putting on don't count", () {
    expect(
      _read([
        _login,
        _attach('helm', '2', 'Armor_Helmet'),
        _attach('theirs', '5', 'Armor_Helmet', who: 'Somebody'),
        _attach('placeholder', '6', 'Armor_Helmet', status: 'local'),
        _attach('gun', '7', 'wep_sidearm'),
        _store('helm', '2', who: 'Somebody'),
      ]),
      {BodySlot.helmet: 'helm'},
    );
  });

  test('another undersuit is another outfit', () {
    expect(
      _read([
        _login,
        _attach('old', '1', 'Armor_Undersuit'),
        _attach('helm', '2', 'Armor_Helmet'),
        _attach('new', '3', 'Armor_Undersuit'),
      ]),
      {BodySlot.undersuit: 'new'},
    );
  });
}
