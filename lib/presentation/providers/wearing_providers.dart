import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/data/profile/drift_hangar_catalog.dart';
import '../../game/data/telemetry/game_log_watcher.dart';
import '../../game/domain/loadout/gear_stats.dart';
import '../../game/domain/loadout/loadout.dart';
import '../../game/domain/loadout/personal_loadout.dart';
import '../../game/domain/telemetry/worn_gear.dart';
import 'app_providers.dart';
import 'lore_providers.dart';
import 'telemetry_providers.dart';

/// What the game's log says is worn; nothing unless "Live data" is on and the
/// game runs.
final wornGearProvider = StreamProvider.autoDispose<WornGear>((ref) {
  if (!ref.watch(telemetryEnabledProvider) || ref.watch(gameRunningProvider).value != true) {
    return const Stream.empty();
  }
  final log = ref.watch(actionmapsLocatorProvider).gameLogs().firstOrNull;
  return log == null ? const Stream.empty() : watchWornGear(log);
});

/// A worn piece as the screen names it.
class WornPiece {
  const WornPiece(this.name, {this.otherVariant = false});

  final String name;

  /// This exact variant isn't in the data: the name and ratings are the base
  /// piece's.
  final bool otherVariant;
}

class Wearing {
  const Wearing({required this.pieces, this.stats});

  /// Null: taken off. A slot that's absent isn't known.
  final Map<BodySlot, WornPiece?> pieces;

  /// What the worn set takes; null when a piece isn't in the data, since a
  /// rating without it could promise more than the set gives.
  final GearStats? stats;
}

final _variant = RegExp(r'_\d\d_\d\d_\d\d$');

/// Class names with names and ratings from the game database.
final wearingProvider = FutureProvider.autoDispose<Wearing?>((ref) async {
  final worn = ref.watch(wornGearProvider).value;
  if (worn == null || worn.isEmpty) return null;
  final db = await ref.watch(universeDbProvider.future);
  if (db == null) return null;

  final classes = [for (final c in worn.values) ?c?.toLowerCase()];
  String base(String c) => c.replaceFirst(_variant, '_01_01_01');
  final ids = await db.itemIdsByClassName([...classes, ...classes.map(base)]);
  final catalog = DriftHangarCatalog(db);
  final parts = await catalog.partOptions(ids.values);

  final pieces = <BodySlot, WornPiece?>{};
  final slots = <LoadoutSlot>[];
  var unrated = false;
  for (final MapEntry(key: slot, value: className) in worn.entries) {
    if (className == null) {
      pieces[slot] = null;
      continue;
    }
    final c = className.toLowerCase();
    final id = ids[c] ?? ids[base(c)];
    final part = parts[id];
    if (part == null) {
      unrated = true;
      pieces[slot] = WornPiece(className);
    } else {
      pieces[slot] = WornPiece(part.spec.name, otherVariant: ids[c] == null);
      slots.add(LoadoutSlot(port: slot.port, itemId: id));
    }
  }
  return Wearing(
    pieces: pieces,
    stats: unrated ? null : simulateGear(slots: slots, stats: await catalog.partStats([for (final s in slots) s.itemId!])),
  );
});
