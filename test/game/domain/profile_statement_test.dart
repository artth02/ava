import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/profile/profile_statement.dart';
import 'package:flutter_test/flutter_test.dart';

EntityHit _hit(EntityKind kind, String id, String name, {String? matched, String? family}) =>
    EntityHit(
      ref: EntityRef(kind: kind, id: id, name: name),
      family: family,
      score: 1,
      matchedText: matched ?? name,
    );

final _gladius = _hit(EntityKind.ship, 'AEGS_Gladius', 'Gladius');
final _arrow = _hit(EntityKind.ship, 'ANVL_Arrow', 'Arrow');
final _panther = _hit(EntityKind.item, 'KLWE_LaserRepeater_S3', 'CF-337 Panther Repeater',
    matched: 'panther repeaters');
final _quant = _hit(EntityKind.commodity, 'Quantanium', 'Quantainium');
final _lorville = _hit(EntityKind.location, 'lorville', 'Lorville');
final _killshot = _hit(EntityKind.item, 'killshot', 'Killshot Rifle');

void main() {
  test('ships: bought, owned, sold or melted; a lost ship is claimed back, not gone', () {
    expect(parseProfileStatement('I bought a Gladius', [_gladius]), isA<ShipBought>());
    expect(parseProfileStatement('I own a Gladius', [_gladius]), isA<ShipBought>());
    expect(parseProfileStatement('I sold my Gladius', [_gladius]), isA<ShipSold>());
    expect(parseProfileStatement('I melted my Gladius', [_gladius]), isA<ShipSold>());
    expect(parseProfileStatement('I lost my Gladius', [_gladius]), isNull);
  });

  test('fits: count, part and ship', () {
    final fit = parseProfileStatement('I put two Panther Repeaters on my Arrow', [_panther, _arrow])
        as PartsFitted;
    expect((fit.item.id, fit.count, fit.ship.id), ('KLWE_LaserRepeater_S3', 2, 'ANVL_Arrow'));
    expect((parseProfileStatement('I installed a Panther Repeater on my Arrow',
            [_panther, _arrow]) as PartsFitted)
        .count, 1);
  });

  test('cargo: gained, held (a total), sold, all of it', () {
    final mined = parseProfileStatement('I mined 32 SCU of Quantainium', [_quant]) as CargoGained;
    expect((mined.scu, mined.total), (32.0, false));
    final held = parseProfileStatement('I have 64 SCU of Quantainium at Lorville',
        [_quant, _lorville]) as CargoGained;
    expect((held.scu, held.total, held.place?.name), (64.0, true, 'Lorville'));
    final sold = parseProfileStatement('I sold 16 SCU of Quantainium', [_quant]) as CargoSold;
    expect(sold.scu, 16);
    expect((parseProfileStatement('I sold my Quantainium', [_quant]) as CargoSold).scu, isNull);
    expect(parseProfileStatement('I mined some Quantainium', [_quant]), isA<Unresolved>());
  });

  test('blueprints by what they make', () {
    final bp = parseProfileStatement('I got the Killshot Rifle blueprint', [_killshot])
        as BlueprintGained;
    expect(bp.target.id, 'killshot');
  });

  test('undo, said several ways', () {
    for (final s in ["that's wrong", 'scratch that', 'forget that', 'undo', 'no, that is wrong']) {
      expect(parseProfileStatement(s, const []), isA<UndoLast>(), reason: s);
    }
  });

  test('a wish, a plan, a question or someone else is no statement', () {
    for (final s in [
      'I want a Gladius',
      "I'm going to sell my Quantainium",
      "I'll buy a Gladius",
      'I need 32 SCU of Quantainium',
      'Should I buy a Gladius?',
      'Do I have a Gladius?',
      'He bought a Gladius',
    ]) {
      expect(parseProfileStatement(s, [_gladius, _quant]), isNull, reason: s);
    }
  });

  test('a name that stands for several (a family, a group) is asked back, never stored', () {
    final hornet = _hit(EntityKind.ship, 'group:ship:hornet', 'Hornet', family: 'group:ship:hornet');
    expect(parseProfileStatement('I bought a Hornet', [hornet]), isA<Unresolved>());
    expect(parseProfileStatement('I bought a new ship', const []), isA<Unresolved>());
    expect(parseProfileStatement('I bought a coffee', const []), isNull);
  });
}
