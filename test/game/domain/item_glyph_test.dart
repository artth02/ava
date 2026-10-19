import 'dart:io';

import 'package:ava/game/domain/lore/item_glyph.dart';
import 'package:ava/game/presentation/widgets/item_glyph_icon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ItemGlyph glyph(String kind, String type, [String? subType, String? line]) =>
      itemGlyphOf(kind: kind, type: type, subType: subType, line: line);

  group('personal weapons by line', () {
    // Lines as the corpus has them (Items.family), counted 2026-09-28.
    for (final (line, expected) in [
      ('SniperRifle', ItemGlyph.sniperRifle),
      ('AssaultRifle', ItemGlyph.assaultRifle),
      ('Rifle', ItemGlyph.rifle),
      ('Pistol', ItemGlyph.pistol),
      ('FragPistol', ItemGlyph.pistol),
      ('SMG', ItemGlyph.smg),
      ('Shotgun', ItemGlyph.shotgun),
      ('LMG', ItemGlyph.lmg),
      ('HMG', ItemGlyph.lmg),
      ('Railgun', ItemGlyph.rocketLauncher),
      ('GrenadeLauncher', ItemGlyph.rocketLauncher),
      ('Knife', ItemGlyph.knife),
      ('Crossbow', ItemGlyph.crossbow),
      ('MedicalDevice', ItemGlyph.medGun),
      ('TractorBeam', ItemGlyph.multiTool),
      ('Grenade', ItemGlyph.grenade),
    ]) {
      test('$line → ${expected.name}', () {
        expect(glyph('fpsWeapon', 'WeaponPersonal', 'Medium', line), expected);
      });
    }

    test('no line: the sub type (a sidearm is Small)', () {
      expect(glyph('fpsWeapon', 'WeaponPersonal', 'Small'), ItemGlyph.pistol);
      expect(glyph('fpsWeapon', 'WeaponPersonal', 'Knife', 'Generic'), ItemGlyph.knife);
    });
  });

  test('armor, clothing and attachments by type', () {
    expect(glyph('armor', 'Char_Armor_Helmet', 'Heavy', 'Heavy'), ItemGlyph.helmet);
    expect(glyph('armor', 'Char_Armor_Torso', 'Light', 'Light'), ItemGlyph.core);
    expect(glyph('armor', 'Char_Armor_Arms', 'Medium'), ItemGlyph.arms);
    expect(glyph('armor', 'Char_Armor_Legs', 'Heavy'), ItemGlyph.legs);
    expect(glyph('armor', 'Char_Armor_Undersuit'), ItemGlyph.undersuit);
    expect(glyph('armor', 'Char_Armor_Backpack', 'Personal'), ItemGlyph.backpack);
    expect(glyph('armor', 'Suit', 'ThrusterPack'), ItemGlyph.jetpack);
    expect(glyph('clothing', 'Char_Clothing_Torso_1'), ItemGlyph.shirt);
    expect(glyph('clothing', 'Char_Clothing_Feet'), ItemGlyph.shoes);
    expect(glyph('attachment', 'WeaponAttachment', 'IronSight', 'IronSight'), ItemGlyph.optic);
    expect(glyph('attachment', 'WeaponAttachment', 'BottomAttachment'), ItemGlyph.underbarrel);
    expect(glyph('attachment', 'WeaponAttachment', 'Magazine'), ItemGlyph.magazine);
    expect(glyph('consumable', 'FPS_Consumable', 'Medical'), ItemGlyph.medPen);
    expect(glyph('consumable', 'FPS_Consumable', 'Hacking'), ItemGlyph.hackingChip);
  });

  test('ship guns by firing style, parts by type', () {
    expect(glyph('weaponGun', 'WeaponGun', 'Gun', 'LaserRepeater'), ItemGlyph.repeater);
    expect(glyph('weaponGun', 'WeaponGun', 'Gun', 'MassDriverCannon'), ItemGlyph.cannon);
    expect(glyph('weaponGun', 'WeaponGun', 'Gun', 'PlasmaCanon'), ItemGlyph.cannon);
    expect(glyph('weaponGun', 'WeaponGun', 'Gun', 'BallisticGatlingTurret'), ItemGlyph.gatling);
    expect(glyph('weaponGun', 'WeaponGun', 'Gun', 'DistortionScattergun'), ItemGlyph.scattergun);
    expect(glyph('weaponGun', 'WeaponGun', 'Rocket', 'RocketPod'), ItemGlyph.rocketPod);
    expect(glyph('cooler', 'Cooler'), ItemGlyph.cooler);
    expect(glyph('powerPlant', 'PowerPlant', 'Power'), ItemGlyph.powerPlant);
    expect(glyph('shield', 'Shield'), ItemGlyph.shield);
    expect(glyph('quantumDrive', 'QuantumDrive'), ItemGlyph.quantumDrive);
    expect(glyph('component', 'JumpDrive'), ItemGlyph.jumpDrive);
    expect(glyph('component', 'MainThruster'), ItemGlyph.mainThruster);
    expect(glyph('component', 'ManneuverThruster'), ItemGlyph.maneuveringThruster);
    expect(glyph('component', 'QuantumFuelTank'), ItemGlyph.quantumFuelTank);
    expect(glyph('component', 'FuelIntake'), ItemGlyph.fuelIntake);
    expect(glyph('component', 'Battery'), ItemGlyph.battery);
    expect(glyph('missile', 'Missile', 'Torpedo'), ItemGlyph.torpedo);
    expect(glyph('missileRack', 'MissileLauncher', 'MissileRack'), ItemGlyph.missileRack);
    expect(glyph('utility', 'Radar', 'MidRangeRadar'), ItemGlyph.radar);
    expect(glyph('utility', 'Turret', 'GunTurret'), ItemGlyph.turret);
    expect(glyph('component', 'WeaponDefensive', 'CountermeasureLauncher'), ItemGlyph.countermeasure);
    expect(glyph('mining', 'WeaponMining', 'Gun', 'MiningLaser'), ItemGlyph.miningLaser);
    expect(glyph('paint', 'Paints'), ItemGlyph.paint);
  });

  test("an unknown type falls back to its kind's, then generic", () {
    expect(glyph('cooler', 'SomethingNew'), ItemGlyph.cooler);
    expect(glyph('other', 'SomethingNew'), ItemGlyph.generic);
  });

  test('familyLine reads the third part of a family id', () {
    expect(familyLine('BEHR:WeaponPersonal:AssaultRifle'), 'AssaultRifle');
    expect(familyLine('UNK:Cooler'), isNull);
    expect(familyLine(null), isNull);
  });

  test('every glyph has its picture in the bundle', () {
    for (final g in ItemGlyph.values) {
      expect(File(itemGlyphAsset(g)).existsSync(), isTrue, reason: '${g.name}: ${itemGlyphAsset(g)}');
    }
  });

  test('every bundled picture is used and credited', () {
    final used = {for (final g in ItemGlyph.values) itemGlyphAsset(g).split('/').last};
    final credits = File('assets/game/glyphs/CREDITS.md').readAsStringSync();
    for (final f in Directory('assets/game/glyphs').listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      if (!name.endsWith('.svg') && !name.endsWith('.png')) continue;
      expect(used, contains(name), reason: 'unused picture');
      expect(credits, contains('`$name`'), reason: 'uncredited picture');
    }
  });
}
