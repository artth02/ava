/// Which half a place belongs to, and what the game calls it.
///
/// Our place ids come from three sources that name the same places (the wiki's
/// star map, its terminals, Strata), and the pilot's saved storage places keep
/// them, so they never change. What this adds is which of them the game's own
/// star map has: those go in the game half with the game's uuids, the rest
/// (asteroid clusters, belts and fields only miners name) in the online one.
library;

import '../../../../core/text/normalize.dart';
import 'draft_rows.dart';

String? _name(Object? v) => v is Map ? v['name'] as String? : null;

/// The wiki's star map rows (`GET /api/locations`) matched to [places]: each
/// place's uuids and slug. A shared name ("Stanton Gateway" in Nyx and in
/// Pyro) goes by its parent or system too; still several, and the place gets
/// none rather than a guess.
List<GameIdDraft> placeGameIds(List<LocationDraft> places, List<Map<String, dynamic>> starmap) {
  final byId = {for (final l in places) l.id: l};
  final byName = <String, List<Map<String, dynamic>>>{};
  final byKey = <String, Map<String, dynamic>>{};
  final slugs = <String, int>{};
  for (final s in starmap) {
    final name = s['name'];
    if (name is! String) continue;
    (byName[normalizeName(name)] ??= []).add(s);
    byKey['starmap_${s['uuid']}'] = s;
    slugs['${s['slug']}'] = (slugs['${s['slug']}'] ?? 0) + 1;
  }
  for (final s in starmap) {
    if (slugs['${s['slug']}'] == 1) byKey['starmap_${s['slug']}'] = s;
  }

  Set<String> above(LocationDraft l) {
    final out = <String>{};
    for (var p = byId[l.parentId]; p != null && out.add(p.nameNorm); p = byId[p.parentId]) {}
    return out;
  }

  Map<String, dynamic>? match(LocationDraft l) {
    final keyed = byKey[l.id];
    if (keyed != null) return keyed;
    var rows = byName[l.nameNorm] ?? const <Map<String, dynamic>>[];
    if (l.kind == 'system') {
      rows = [for (final r in rows) if (const {'Star', 'SolarSystem'}.contains(_name(r['type']))) r];
      return rows.firstOrNull;
    }
    if (rows.length > 1) {
      final up = above(l);
      rows = [for (final r in rows) if (up.contains(normalizeName(_name(r['parent']) ?? ''))) r];
    }
    return rows.length == 1 ? rows.single : null;
  }

  return [
    for (final l in places)
      if (match(l) case final s?) ...[
        GameIdDraft(EntityKind.location, l.id, GameIdType.uuid, '${s['uuid']}'),
        if (s['slug'] case final String slug) GameIdDraft(EntityKind.location, l.id, GameIdType.slug, slug),
      ],
  ];
}

/// The ids of [places] the game half keeps: every star system, every place the
/// game's star map has ([known]), every one in [referenced] (the game build's
/// own terminals and found-at places) and whatever those sit under.
Set<String> gamePlaces(List<LocationDraft> places, {required Set<String> known, required Set<String> referenced}) {
  final byId = {for (final l in places) l.id: l};
  final keep = <String>{};
  for (final l in places) {
    if (l.kind != 'system' && !known.contains(l.id) && !referenced.contains(l.id)) continue;
    for (LocationDraft? at = l; at != null && keep.add(at.id); at = byId[at.parentId]) {}
  }
  return keep;
}
