/// Fixed identifiers stamped into `CorpusMeta` and used to pin the
/// corpus-builder's data sources. Bump [kCorpusVersion] whenever the ingest
/// logic changes shape (new chunk format, new table columns) so a stale
/// on-disk corpus can be told apart from a fresh one.
library;

/// Bumped on any ingest/schema shape change (not on a routine data refresh).
const int kCorpusVersion = 1;

/// Star Citizen LIVE version this corpus targets, for display and staleness
/// checks. Best-effort — set to whatever `version`/`game_version` the API
/// responses report at fetch time.
const String kGameVersion = '4.10.0';

/// `api.star-citizen.wiki` (`StarCitizenWiki/API`) — build-time only, never
/// called by the running app. Non-commercial use; must be credited wherever
/// lore answers cite their sources.
const String kScWikiApiBase = 'https://api.star-citizen.wiki/api';
const String kScWikiAttribution = 'api.star-citizen.wiki, CC BY-SA 4.0';
const String kScWikiUserAgent = 'AVA-corpus-builder/1.0 (+https://github.com/artth02/ava)';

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
    'Strata (seeknd.github.io/Strata) — community mining data, not affiliated with CIG';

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
