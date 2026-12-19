/// Fixed identifiers stamped into `CorpusMeta` and used to pin the
/// corpus-builder's data sources. Bump [kCorpusVersion] whenever the ingest
/// logic changes shape (new chunk format, new table columns) so a stale
/// on-disk corpus can be told apart from a fresh one.
library;

/// Bumped on any ingest/schema shape change (not on a routine data refresh).
const int kCorpusVersion = 11;

// The game version a corpus holds is read from the API at fetch time
// (`gameVersionOf`, `corpus_build.dart`), never set by hand.

/// `api.star-citizen.wiki` (`StarCitizenWiki/API`) — build-time only, never
/// called by the running app. It states no license for the data it serves
/// (checked 2026-09-27: "All content on this site not authored by its host
/// or users are property of their respective owners"); the game data and
/// text are Cloud Imperium's, used non-commercially as fan content and
/// credited wherever an answer cites them.
const String kScWikiApiBase = 'https://api.star-citizen.wiki/api';
const String kScWikiAttribution = 'api.star-citizen.wiki (Star Citizen Wiki API)';

/// Says who is asking, with a page its maintainers can open (the repository
/// is private).
const String kScWikiUserAgent = 'AVA-corpus-builder/1.0 (+https://artth02.github.io/ava/)';

/// `LoreChunks.license`: what a chunk's text is, and so on what basis it is
/// reused. [kLicenseGameData]: A.V.A's own lines built from game data (stats,
/// prices, loadouts). [kLicenseCigText]: Cloud Imperium's own words
/// (Galactapedia articles, in-game descriptions), reproduced as fan content.
const String kLicenseGameData = 'game-data';
const String kLicenseCigText = 'cig-text';

/// What a reply credits (`LoreReply.sources`), by where its facts came from.
const String kGameDataCredit = 'Star Citizen game data via api.star-citizen.wiki';
const String kGalactapediaCredit = 'Galactapedia, © Cloud Imperium Games';
const String kGameTextCredit = 'In-game text, © Cloud Imperium Games';
/// Terminal prices, from UEX's own feeds (`uex_source.dart`).
const String kUexCredit = 'Terminal prices: UEX (uexcorp.space)';
const String kUexAttribution = 'UEX (uexcorp.space): community-reported terminal prices';

/// Credit for the pictures `EntityImages` links to: hosted by the Star
/// Citizen Wiki (starcitizen.tools), game art © Cloud Imperium Games, shown
/// only under its fan-content terms. Stored in `CorpusMeta` as
/// `imageAttribution`.
const String kImageAttribution =
    'Images: starcitizen.tools (Star Citizen Wiki), © Cloud Imperium Games';

/// [SeekND/Strata](https://github.com/SeekND/Strata) `mining_data.json` —
/// build-time only, never called by the running app. **No LICENSE file in
/// the repo** (checked live) — its numbers are game-mechanic facts (ore
/// instability/resistance/scanner-signal values), the same category as
/// everything already ingested from `api.star-citizen.wiki`, so this is
/// treated the same way: fetched fresh at build time (never vendored into
/// this repo), and always credited wherever a lore answer cites its source.
/// See `docs/lore-corpus-sources.md` for the full caveat.
const String kStrataMiningDataUrl =
    'https://raw.githubusercontent.com/SeekND/Strata/main/data/mining_data.json';
const String kStrataAttribution =
    'Strata (seeknd.github.io/Strata): community mining data, not affiliated with CIG';

/// The API's item `type` (every one `GET /api/items/filters` listed on
/// 2026-09-28) → the `ItemKind` name it's stored as. The `Char_*` and
/// `Flair_*` families are matched by prefix ([itemKindOf]).
final Map<String, String> kItemKindOfApiType = {
  'WeaponGun': 'weaponGun',
  'Missile': 'missile',
  'MissileLauncher': 'missileRack',
  'Shield': 'shield',
  'PowerPlant': 'powerPlant',
  'Cooler': 'cooler',
  'QuantumDrive': 'quantumDrive',
  'TractorBeam': 'utility',
  'Turret': 'utility',
  'Radar': 'utility',
  // Every other ship part.
  for (final t in [
    'FlightController', 'FuelTank', 'QuantumFuelTank', 'ExternalFuelTank', 'FuelIntake',
    'LifeSupportGenerator', 'JumpDrive', 'EMP', 'QuantumInterdictionGenerator', 'SelfDestruct',
    'TurretBase', 'UtilityTurret', 'WeaponDefensive', 'WeaponMount', 'BombLauncher',
    'GroundVehicleMissileLauncher', 'Bomb', 'SpaceMine', 'ToolArm', 'TowingBeam', 'MainThruster',
    'ManneuverThruster', 'Armor', 'Module', 'Relay', 'Battery', 'ShieldController',
    'CoolerController', 'EnergyController', 'WeaponController', 'MissileController',
    'WheeledController', 'LightController', 'CommsController', 'DoorController',
    'TargetSelector', 'DockingCollar', 'DockingAnimator', 'AttachedPart', 'AIModule',
    'SeatDashboard', 'Seat', 'SeatAccess', 'Display', 'Door', 'Elevator', 'ControlPanel',
  ])
    t: 'component',
  for (final t in ['WeaponMining', 'MiningModifier', 'SalvageHead', 'SalvageModifier', 'Gadget'])
    t: 'mining',
  'WeaponPersonal': 'fpsWeapon',
  'Grenade': 'fpsWeapon',
  'WeaponAttachment': 'attachment',
  'Suit': 'armor',
  for (final t in ['Food', 'Drink', 'FPS_Consumable', 'Bottle']) t: 'consumable',
  'Paints': 'paint',
  for (final t in [
    'Usable', 'Misc', 'RemovableChip', 'Container', 'InventoryContainer', 'MobiGlas',
    'Currency', 'Crafter', 'SalvageFillerStation',
  ])
    t: 'other',
};

/// Item types never ingested: `Cargo` is commodity crates ("AcryliPlex
/// Composite"), whose names are the commodities' own, and an item beats a
/// commodity on a tied name, so every "where can I sell …" would have
/// answered about a crate.
const Set<String> kSkippedItemTypes = {'Cargo'};

/// The `ItemKind` name for an API item [type], or null for a type this
/// table doesn't know (stored as `other`, and counted by the caller so a
/// new type is noticed).
String? itemKindOf(String type) {
  final known = kItemKindOfApiType[type];
  if (known != null) return known;
  if (type.startsWith('Char_Armor_')) return 'armor';
  if (type.startsWith('Char_Clothing_') ||
      type.startsWith('Char_Accessory_') ||
      type.startsWith('Char_Head_')) {
    return 'clothing';
  }
  if (type.startsWith('Flair_')) return 'flair';
  return null;
}

/// The item kinds whose rows carry the ports the loadout editor rebuilds on
/// a swap (a gun mount's gun slot, a rack's missiles). A helmet's ports
/// (its visor, its flair) aren't a ship's loadout.
const Set<String> kItemKindsWithPorts = {
  'weaponGun', 'missileRack', 'shield', 'powerPlant', 'cooler', 'quantumDrive', 'utility',
  'component', 'mining',
};

/// The personal gear whose ports make a pilot's own loadout: what an
/// undersuit, core, legs or backpack carries (weapons, magazines, med pens,
/// gadgets) and a weapon's attachment slots (optic, barrel, underbarrel,
/// magazine).
const Set<String> kPersonalKindsWithPorts = {'armor', 'fpsWeapon'};

/// API item types whose family line is a phrase pilots say for the whole
/// line ("laser repeater", "sniper rifle", "power plant"): `EntityIndex`
/// makes a family alias of it. Any other type's line is a coarse `sub_type`
/// ("Heavy", "Light", "Medium" on armor), which would have made "light
/// fighter" and "how heavy" name a family of helmets.
const Set<String> kFamilyAliasApiTypes = {
  'WeaponGun', 'Missile', 'MissileLauncher', 'Shield', 'PowerPlant', 'Cooler', 'QuantumDrive',
  'TractorBeam', 'Turret', 'Radar', 'WeaponPersonal',
};

/// The kinds a player owns as looks, not gear: their colour variants match
/// by their exact name only (`EntityName.fuzzy`) and get no chunk of their
/// own (only the base variant does) — twenty jackets differing only in
/// colour would otherwise crowd every fuzzy and vector search.
const Set<String> kCosmeticItemKindNames = {'paint', 'flair', 'clothing', 'armor'};
