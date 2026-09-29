/// Wires the Loadout tab: the loadout open in it, its slots as the pilot
/// filled them (`resolveGear`), and what they add up to (`simulateGear`).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;

import '../../game/domain/loadout/gear_stats.dart';
import '../../game/domain/loadout/loadout.dart';
import '../../game/domain/loadout/personal_loadout.dart';
import '../../game/domain/profile/hangar_catalog.dart';
import '../../game/domain/profile/pilot_profile.dart';
import 'hangar_providers.dart';
import 'profile_providers.dart';

/// The personal loadout open in the tab (its id); null for the first one.
final selectedLoadoutProvider = StateProvider<String?>((_) => null);

/// How the tab shows a loadout: the body with its slots around it, or the
/// grouped list.
enum LoadoutViewMode { layout, list }

/// Session state; a narrow tab shows the list whatever this says.
final loadoutViewModeProvider = StateProvider<LoadoutViewMode>((_) => LoadoutViewMode.layout);

/// One personal loadout as the tab shows it.
class GearView {
  const GearView({required this.loadout, required this.slots, required this.parts});

  final PersonalLoadout loadout;
  final List<LoadoutSlot> slots;

  /// Every item [slots] hold, by id.
  final Map<String, PartOption> parts;
}

/// Rebuilt on every profile change.
final gearViewProvider = FutureProvider.family<GearView?, String>((ref, loadoutId) async {
  final pilot = await ref.watch(pilotSnapshotProvider.future);
  final loadout = pilot.loadouts.where((l) => l.id == loadoutId).firstOrNull;
  final catalog = await ref.watch(hangarCatalogProvider.future);
  if (loadout == null || catalog == null) return null;
  final slots = await resolveGear(catalog, pilot.gearOf(loadoutId));
  final parts = await catalog.partOptions({
    for (final s in slots)
      if (s.itemId != null) s.itemId!,
  });
  return GearView(loadout: loadout, slots: slots, parts: parts);
});

/// The loadout's stats; null until its slots are in.
final gearStatsProvider = FutureProvider.family<GearStats?, String>((ref, loadoutId) async {
  final view = await ref.watch(gearViewProvider(loadoutId).future);
  final catalog = await ref.watch(hangarCatalogProvider.future);
  if (view == null || catalog == null) return null;
  final stats = await catalog.partStats({
    for (final s in view.slots)
      if (s.itemId != null) s.itemId!,
  });
  return simulateGear(slots: view.slots, stats: stats);
});
