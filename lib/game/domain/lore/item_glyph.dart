/// Which picture stands for an item when there's no photo of it: a sniper
/// rifle for a sniper rifle, a helmet for a helmet, a snowflake for a
/// cooler. Decided from what the corpus already knows about every item: its
/// `ItemKind`, the API `type` and `sub_type`, and the weapon line in its
/// family (`BEHR:WeaponPersonal:AssaultRifle` → "AssaultRifle").
library;

enum ItemGlyph {
  // Personal weapons.
  pistol,
  smg,
  assaultRifle,
  rifle,
  sniperRifle,
  shotgun,
  lmg,
  rocketLauncher,
  grenade,
  knife,
  crossbow,
  medGun,
  multiTool,
  // Armor.
  helmet,
  core,
  arms,
  legs,
  undersuit,
  backpack,
  jetpack,
  // Clothing.
  hat,
  shirt,
  pants,
  shoes,
  gloves,
  glasses,
  // Weapon attachments.
  optic,
  barrel,
  underbarrel,
  magazine,
  // Consumables.
  food,
  drink,
  medPen,
  hackingChip,
  oxygen,
  // Ship guns: [shipWeapon] stands for them all (the weapons pool).
  shipWeapon,
  repeater,
  cannon,
  gatling,
  scattergun,
  beam,
  rocketPod,
  // Ordnance and mounts.
  missile,
  torpedo,
  bomb,
  missileRack,
  turret,
  countermeasure,
  emp,
  interdiction,
  // Ship components.
  powerPlant,
  cooler,
  shield,
  quantumDrive,
  radar,
  fuelTank,
  lifeSupport,
  flightController,
  jumpDrive,
  mainThruster,
  maneuveringThruster,
  quantumFuelTank,
  fuelIntake,
  battery,
  hullArmor,
  module,
  selfDestruct,
  component,
  // Industrial.
  miningLaser,
  ore,
  salvage,
  tractorBeam,
  // Everything else.
  paint,
  flair,
  trophy,
  container,
  mobiGlas,
  currency,
  generic,
}

/// The weapon line of a family id (`MAKER:Type:Line`), null when it has
/// none.
String? familyLine(String? family) {
  if (family == null) return null;
  final parts = family.split(':');
  return parts.length < 3 ? null : parts[2];
}

/// The glyph for an item of `ItemKind` [kind] (its name, "fpsWeapon"), API
/// [type] ("WeaponPersonal"), [subType] and weapon [line] ("SniperRifle").
/// The most specific match wins: the line, then the type (and sub type),
/// then the kind; [ItemGlyph.generic] only for what none of them place.
ItemGlyph itemGlyphOf({
  required String kind,
  required String type,
  String? subType,
  String? line,
}) =>
    _byType(type, subType, line) ?? _byKind(kind);

ItemGlyph? _byType(String type, String? subType, String? line) {
  switch (type) {
    case 'WeaponPersonal':
      return _personalWeapon(line) ?? _personalWeapon(subType) ?? ItemGlyph.assaultRifle;
    case 'Grenade':
      return ItemGlyph.grenade;
    case 'WeaponGun':
      return _shipGun(line ?? '');
    case 'Char_Armor_Helmet':
      return ItemGlyph.helmet;
    case 'Char_Armor_Torso':
      return ItemGlyph.core;
    case 'Char_Armor_Arms':
      return ItemGlyph.arms;
    case 'Char_Armor_Legs':
      return ItemGlyph.legs;
    case 'Char_Armor_Undersuit':
      return ItemGlyph.undersuit;
    case 'Char_Armor_Backpack' || 'Char_Clothing_Backpack':
      return ItemGlyph.backpack;
    case 'Suit':
      return ItemGlyph.jetpack;
    case 'Char_Clothing_Hat':
      return ItemGlyph.hat;
    case 'Char_Clothing_Legs':
      return ItemGlyph.pants;
    case 'Char_Clothing_Feet':
      return ItemGlyph.shoes;
    case 'Char_Clothing_Hands':
      return ItemGlyph.gloves;
    case 'Char_Accessory_Eyes':
      return ItemGlyph.glasses;
    case 'WeaponAttachment':
      return switch (subType) {
        'IronSight' => ItemGlyph.optic,
        'Barrel' => ItemGlyph.barrel,
        'BottomAttachment' || 'Utility' => ItemGlyph.underbarrel,
        'Magazine' => ItemGlyph.magazine,
        'Missile' => ItemGlyph.missile,
        _ => null,
      };
    case 'Food':
      return ItemGlyph.food;
    case 'Drink' || 'Bottle':
      return ItemGlyph.drink;
    case 'FPS_Consumable':
      return switch (subType) {
        'Hacking' => ItemGlyph.hackingChip,
        // An oxygen pen is a pen like a med pen.
        _ => ItemGlyph.medPen,
      };
    case 'Missile':
      return subType == 'Torpedo' ? ItemGlyph.torpedo : ItemGlyph.missile;
    case 'Bomb' || 'SpaceMine':
      return ItemGlyph.bomb;
    case 'MissileLauncher' || 'BombLauncher' || 'GroundVehicleMissileLauncher':
      return ItemGlyph.missileRack;
    case 'Turret' || 'TurretBase' || 'UtilityTurret':
      return ItemGlyph.turret;
    case 'WeaponDefensive':
      return ItemGlyph.countermeasure;
    case 'EMP':
      return ItemGlyph.emp;
    case 'QuantumInterdictionGenerator':
      return ItemGlyph.interdiction;
    case 'PowerPlant':
      return ItemGlyph.powerPlant;
    case 'Cooler':
      return ItemGlyph.cooler;
    case 'Shield':
      return ItemGlyph.shield;
    case 'QuantumDrive':
      return ItemGlyph.quantumDrive;
    case 'JumpDrive':
      return ItemGlyph.jumpDrive;
    case 'MainThruster':
      return ItemGlyph.mainThruster;
    case 'ManneuverThruster':
      return ItemGlyph.maneuveringThruster;
    case 'Radar':
      return ItemGlyph.radar;
    case 'FuelTank' || 'ExternalFuelTank':
      return ItemGlyph.fuelTank;
    case 'QuantumFuelTank':
      return ItemGlyph.quantumFuelTank;
    case 'FuelIntake':
      return ItemGlyph.fuelIntake;
    case 'Battery':
      return ItemGlyph.battery;
    case 'LifeSupportGenerator':
      return ItemGlyph.lifeSupport;
    case 'FlightController':
      return ItemGlyph.flightController;
    case 'Armor':
      return ItemGlyph.hullArmor;
    case 'Module':
      return ItemGlyph.module;
    case 'SelfDestruct':
      return ItemGlyph.selfDestruct;
    case 'WeaponMining':
      return ItemGlyph.miningLaser;
    case 'MiningModifier':
      return ItemGlyph.ore;
    case 'SalvageHead' || 'SalvageModifier':
      return ItemGlyph.salvage;
    case 'TractorBeam' || 'TowingBeam':
      return ItemGlyph.tractorBeam;
    case 'Paints':
      return ItemGlyph.paint;
    case 'Container' || 'InventoryContainer' || 'Cargo':
      return ItemGlyph.container;
    case 'Usable' when subType == 'Cargo':
      return ItemGlyph.container;
    case 'Currency':
      return ItemGlyph.currency;
    case 'MobiGlas':
      return ItemGlyph.mobiGlas;
    case 'RemovableChip':
      return ItemGlyph.hackingChip;
    case 'Misc':
      return switch (subType) {
        'Trophy' => ItemGlyph.trophy,
        'Magazine' => ItemGlyph.magazine,
        'Harvestable' || 'Mineable' => ItemGlyph.ore,
        'Gadget' || 'Utility' => ItemGlyph.multiTool,
        'Consumable' => ItemGlyph.food,
        'Fuse' => ItemGlyph.component,
        'Flair_Static' || 'Flair_Wall_Picture' => ItemGlyph.flair,
        _ => null,
      };
  }
  if (type.startsWith('Char_Clothing_Torso')) return ItemGlyph.shirt;
  if (type.startsWith('Flair_')) return ItemGlyph.flair;
  return null;
}

/// A personal weapon's line ("SniperRifle") or, without one, its sub type
/// ("Small" is a sidearm).
ItemGlyph? _personalWeapon(String? v) => switch (v) {
      'Pistol' || 'FragPistol' || 'ToyPistol' || 'Small' => ItemGlyph.pistol,
      'SMG' => ItemGlyph.smg,
      'AssaultRifle' || 'Medium' => ItemGlyph.assaultRifle,
      'Rifle' => ItemGlyph.rifle,
      'SniperRifle' => ItemGlyph.sniperRifle,
      'Shotgun' => ItemGlyph.shotgun,
      'LMG' || 'HMG' => ItemGlyph.lmg,
      'Launcher' || 'MissileLauncher' || 'GrenadeLauncher' || 'Railgun' || 'Large' =>
        ItemGlyph.rocketLauncher,
      'Grenade' || 'LaserMine' => ItemGlyph.grenade,
      'Knife' => ItemGlyph.knife,
      'Crossbow' => ItemGlyph.crossbow,
      'MedicalDevice' => ItemGlyph.medGun,
      'Utility' || 'Gadget' || 'TractorBeam' || 'FireExtinguisher' => ItemGlyph.multiTool,
      _ => null,
    };

/// A ship gun by its line ("LaserRepeater", "BallisticGatlingTurret"):
/// the firing style decides, not the damage type.
ItemGlyph _shipGun(String line) {
  final l = line.toLowerCase();
  if (l.contains('rocketpod')) return ItemGlyph.rocketPod;
  if (l.contains('gatling')) return ItemGlyph.gatling;
  if (l.contains('scattergun')) return ItemGlyph.scattergun;
  if (l.contains('repeater')) return ItemGlyph.repeater;
  if (l.contains('beam')) return ItemGlyph.beam;
  return ItemGlyph.cannon;
}

ItemGlyph _byKind(String kind) => switch (kind) {
      'fpsWeapon' => ItemGlyph.assaultRifle,
      'weaponGun' => ItemGlyph.cannon,
      'missile' => ItemGlyph.missile,
      'missileRack' => ItemGlyph.missileRack,
      'shield' => ItemGlyph.shield,
      'powerPlant' => ItemGlyph.powerPlant,
      'cooler' => ItemGlyph.cooler,
      'quantumDrive' => ItemGlyph.quantumDrive,
      'utility' || 'component' => ItemGlyph.component,
      'mining' => ItemGlyph.ore,
      'attachment' => ItemGlyph.barrel,
      'armor' => ItemGlyph.core,
      'clothing' => ItemGlyph.shirt,
      'consumable' => ItemGlyph.food,
      'paint' => ItemGlyph.paint,
      'flair' => ItemGlyph.flair,
      _ => ItemGlyph.generic,
    };
