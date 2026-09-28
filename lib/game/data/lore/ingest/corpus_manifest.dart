/// Fixed identifiers stamped into `CorpusMeta` and used to pin the
/// corpus-builder's data sources. Bump [kCorpusVersion] whenever the ingest
/// logic changes shape (new chunk format, new table columns) so a stale
/// on-disk corpus can be told apart from a fresh one.
library;

/// Bumped on any ingest/schema shape change (not on a routine data refresh).
const int kCorpusVersion = 6;

/// Star Citizen LIVE version this corpus targets, for display and staleness
/// checks. Best-effort — set to whatever `version`/`game_version` the API
/// responses report at fetch time.
const String kGameVersion = '4.10.0';

/// `api.star-citizen.wiki` (`StarCitizenWiki/API`) — build-time only, never
/// called by the running app. It states no license for the data it serves
/// (checked 2026-09-27: "All content on this site not authored by its host
/// or users are property of their respective owners"); the game data and
/// text are Cloud Imperium's, used non-commercially as fan content and
/// credited wherever an answer cites them.
const String kScWikiApiBase = 'https://api.star-citizen.wiki/api';
const String kScWikiAttribution = 'api.star-citizen.wiki (Star Citizen Wiki API)';
const String kScWikiUserAgent = 'AVA-corpus-builder/1.0 (+https://github.com/artth02/ava)';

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
const String kUexCredit = 'Terminal prices: UEX (uexcorp.space) via api.star-citizen.wiki';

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

/// One `[ItemKind]` mapped to the API's `filter[type]` value(s) that make it
/// up (verified against `GET /api/items/filters` — the API's `type` taxonomy
/// doesn't line up 1:1 with ours, some kinds fold in more than one API type).
const Map<String, List<String>> kItemKindApiTypes = {
  'weaponGun': ['WeaponGun'],
  'missile': ['Missile'],
  'missileRack': ['MissileLauncher'],
  'shield': ['Shield'],
  'powerPlant': ['PowerPlant'],
  'cooler': ['Cooler'],
  'quantumDrive': ['QuantumDrive'],
  'utility': ['TractorBeam', 'Turret', 'Radar'],
};
