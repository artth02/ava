/// Wires the Hangar tab: its section, the corpus side of the editor
/// ([HangarCatalog]), manual edits to the pilot profile, and the opt-in
/// pictures.
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/net/disk_image_cache.dart';
import '../../game/data/profile/drift_hangar_catalog.dart';
import '../../game/domain/loadout/loadout.dart';
import '../../game/domain/loadout/loadout_simulator.dart';
import '../../game/domain/lore/item_glyph.dart';
import '../../game/domain/lore/lore_entities.dart';
import '../../game/domain/profile/hangar_catalog.dart';
import '../../game/domain/profile/pilot_profile.dart';
import 'lore_providers.dart';
import 'profile_providers.dart';

/// The Hangar tab's sections.
enum HangarTab { ships, cargo, items, blueprints, history }

final hangarTabProvider = StateProvider<HangarTab>((_) => HangarTab.ships);

/// The owned ship open in the editor (its own id), null for none.
final selectedOwnedShipProvider = StateProvider<String?>((_) => null);

/// Null without an installed corpus.
final hangarCatalogProvider = FutureProvider<HangarCatalog?>((ref) async {
  final db = await ref.watch(universeDbProvider.future);
  return db == null ? null : DriftHangarCatalog(db);
});

/// Records a change made in the Hangar ([ChangeSource.manual]), undoable
/// like any other.
final hangarEditProvider = Provider<Future<ProfileChange> Function(List<ProfileEdit>, String)>(
  (ref) => (edits, summary) async {
    final repo = await ref.read(pilotProfileRepositoryProvider.future);
    return repo.apply(edits, source: ChangeSource.manual, summary: summary);
  },
);

/// One owned ship as the editor shows it.
class ShipLoadoutView {
  const ShipLoadoutView({required this.ship, required this.slots, required this.parts});

  final OwnedShip ship;
  final List<LoadoutSlot> slots;

  /// Every part [slots] hold, by id.
  final Map<String, PartOption> parts;
}

/// Rebuilt on every profile change, so a fit said aloud shows at once.
final shipLoadoutProvider = FutureProvider.family<ShipLoadoutView?, String>((
  ref,
  ownedShipId,
) async {
  final pilot = await ref.watch(pilotSnapshotProvider.future);
  final ship = pilot.ships.where((s) => s.id == ownedShipId).firstOrNull;
  final catalog = await ref.watch(hangarCatalogProvider.future);
  if (ship == null || catalog == null) return null;
  final slots = await resolveLoadout(catalog, ship.shipId, pilot.fittedOn(ship.id));
  final parts = await catalog.partOptions({
    for (final s in slots)
      if (s.itemId != null) s.itemId!,
  });
  return ShipLoadoutView(ship: ship, slots: slots, parts: parts);
});

/// Which power mode the editor's stats show (session state).
final powerModeProvider = StateProvider<PowerMode>((_) => PowerMode.shields);

/// The pips the pilot set, per owned ship and mode: draw path → segments
/// (`simulateLoadout`'s allocation). Session state: a new launch starts at
/// the stock totals' every-part-at-its-most.
final pipsProvider =
    StateProvider.family<Map<String, double>, ({String ownedShipId, PowerMode mode})>((_, _) => const {});

/// What the simulator needs besides the port tree, fetched once per
/// loadout (a pip only re-runs the simulation, never the queries).
class SimInputs {
  const SimInputs({required this.slots, required this.specs, required this.stats, required this.ship});

  final List<LoadoutSlot> slots;
  final Map<String, ItemSpec> specs;
  final Map<String, Map<Measure, MeasureValue>> stats;
  final Map<Measure, MeasureValue> ship;
}

final simInputsProvider = FutureProvider.family<SimInputs?, String>((ref, ownedShipId) async {
  final view = await ref.watch(shipLoadoutProvider(ownedShipId).future);
  final catalog = await ref.watch(hangarCatalogProvider.future);
  if (view == null || catalog == null) return null;
  final ids = {
    for (final s in view.slots)
      if (s.itemId != null) s.itemId!,
  };
  return SimInputs(
    slots: view.slots,
    specs: await catalog.items(ids),
    stats: await catalog.partStats(ids),
    ship: await catalog.shipStats(view.ship.shipId),
  );
});

/// The owned ship's stats in the chosen mode with the pilot's pips; null
/// until the inputs are in.
final loadoutStatsProvider = Provider.family<LoadoutStats?, String>((ref, ownedShipId) {
  final inputs = ref.watch(simInputsProvider(ownedShipId)).value;
  if (inputs == null) return null;
  final mode = ref.watch(powerModeProvider);
  return simulateLoadout(
    slots: inputs.slots,
    specs: inputs.specs,
    stats: inputs.stats,
    ship: inputs.ship,
    mode: mode,
    allocation: ref.watch(pipsProvider((ownedShipId: ownedShipId, mode: mode))),
  );
});

/// Whether the Hangar and the Loadout show real pictures. Off for good
/// (decided 2026-10-17): every entity shows its icon. The links in the
/// corpus, the disk cache and `SettingsStore.showPictures` are kept, so
/// bringing pictures back is this provider reading the setting again and
/// the Lore card's toggle coming back (git history, 1.62.0).
final showPicturesProvider = Provider<bool>((_) => false);

final imageFetcherProvider = Provider<ImageFetcher>((_) => HttpImageFetcher());

/// `<app-support>/images/`.
final diskImageCacheProvider = FutureProvider<DiskImageCache>((ref) async {
  final dir = (await getApplicationSupportDirectory()).path;
  return DiskImageCache(
    dir: Directory(p.join(dir, 'images')),
    fetcher: ref.watch(imageFetcherProvider),
  );
});

/// Every item's icon by id, read once per corpus (a single query over
/// ~9,000 rows); empty without a corpus.
final itemGlyphsProvider = FutureProvider<Map<String, ItemGlyph>>((ref) async {
  final catalog = await ref.watch(hangarCatalogProvider.future);
  return catalog == null ? const {} : catalog.itemGlyphs();
});

/// An entity's picture on disk; null while pictures are off, when the
/// corpus has none, or when it couldn't be fetched.
final entityPictureProvider = FutureProvider.family<File?, ({EntityKind kind, String id})>((
  ref,
  key,
) async {
  if (!ref.watch(showPicturesProvider)) return null;
  final catalog = await ref.watch(hangarCatalogProvider.future);
  if (catalog == null) return null;
  final url = (await catalog.pictures(key.kind, [key.id]))[key.id];
  if (url == null) return null;
  return (await ref.watch(diskImageCacheProvider.future)).file(url);
});
