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
import '../../game/domain/lore/lore_entities.dart';
import '../../game/domain/profile/hangar_catalog.dart';
import '../../game/domain/profile/pilot_profile.dart';
import 'app_providers.dart';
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

final showPicturesProvider = NotifierProvider<ShowPictures, bool>(ShowPictures.new);

class ShowPictures extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).showPictures;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setShowPictures(on);
    state = on;
  }
}

final imageFetcherProvider = Provider<ImageFetcher>((_) => HttpImageFetcher());

/// `<app-support>/images/`.
final diskImageCacheProvider = FutureProvider<DiskImageCache>((ref) async {
  final dir = (await getApplicationSupportDirectory()).path;
  return DiskImageCache(
    dir: Directory(p.join(dir, 'images')),
    fetcher: ref.watch(imageFetcherProvider),
  );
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
