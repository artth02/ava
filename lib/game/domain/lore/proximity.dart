/// How close a place is to the pilot, from the location tree alone — the
/// sources carry no coordinates, so this is "same planet, same system,
/// another system", never a distance. Pure: [PlacePath]s in, a tier out.
library;

import 'lore_entities.dart';

/// Closest first — [Nearness.index] is the sort key.
enum Nearness {
  /// The place is where the pilot is, or contains it (mining Hurston while
  /// at Lorville).
  here,

  /// Shares a parent below the star system (Magda and Lorville both sit
  /// under Hurston; Yela Belt under Yela).
  nearby,

  /// Only the star system is shared.
  sameSystem,

  /// Nothing shared: another system, or a place with no known tree.
  elsewhere,
}

/// Where [to] stands relative to [from] (the pilot's place).
Nearness nearness(PlacePath from, PlacePath to) {
  if (from.isEmpty || to.isEmpty) return Nearness.elsewhere;
  final fromIds = from.ids;
  final toIds = to.ids.toSet();
  final shared = fromIds.where(toIds.contains).firstOrNull;
  if (shared == null) return Nearness.elsewhere;
  if (fromIds.contains(to.ids.first) && to.ids.first != fromIds.last) return Nearness.here;
  if (shared == fromIds.last) return Nearness.sameSystem;
  return Nearness.nearby;
}

/// [hits] with the most specific place named ahead of the other places, so
/// whatever takes "the first place" gets the one the pilot meant: of several
/// places, the one whose path holds the most of the others ("I am on Stanton,
/// close to Crusader" → Crusader, since Stanton is on its path). Places with
/// no such relation keep the order they came in; everything else keeps its
/// position.
List<EntityHit> mostSpecificPlaceFirst(
    List<EntityHit> hits, PlacePath Function(String locationId) placeOf) {
  final places = [
    for (final h in hits)
      if (h.ref.kind == EntityKind.location) h,
  ];
  if (places.length < 2) return hits;
  final named = {for (final p in places) p.ref.id};
  int contains(EntityHit p) =>
      placeOf(p.ref.id).ids.where((id) => id != p.ref.id && named.contains(id)).length;
  var best = places.first;
  var bestScore = contains(best);
  for (final p in places.skip(1)) {
    final score = contains(p);
    if (score > bestScore) (best, bestScore) = (p, score);
  }
  if (identical(best, places.first)) return hits;
  final firstPlace = hits.indexOf(places.first);
  return [
    for (final (i, h) in hits.indexed)
      if (i == firstPlace) ...[best, h] else if (!identical(h, best)) h,
  ];
}

/// [items] closest to [from] first. Stable: within a tier the incoming order
/// (richest yield, best price) is kept.
List<T> byNearness<T>(List<T> items, PlacePath from, PlacePath Function(T) pathOf) {
  final indexed = [
    for (var i = 0; i < items.length; i++)
      (i: i, tier: nearness(from, pathOf(items[i])).index, item: items[i]),
  ]..sort((a, b) => a.tier != b.tier ? a.tier.compareTo(b.tier) : a.i.compareTo(b.i));
  return [for (final e in indexed) e.item];
}
