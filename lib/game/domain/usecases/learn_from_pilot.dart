/// Turns what the pilot says about their own progress
/// ([parseProfileStatement]) into a recorded change to their profile, and
/// says back exactly what was noted ("Noted: 32 SCU of Quantainium, 64 SCU in
/// total."), never polished. Anything it can't place is asked back, never
/// stored; a change can be undone ("scratch that", or Undo in the chat).
library;

import '../lore/lore_entities.dart';
import '../loadout/loadout.dart';
import '../profile/pilot_profile.dart';
import '../profile/profile_catalog.dart';
import '../profile/profile_statement.dart';

/// What one statement did.
class LearnOutcome {
  const LearnOutcome(this.reply, {this.change});

  /// Said back to the pilot.
  final String reply;

  /// The recorded change, null when nothing was stored (asked back, nothing
  /// to undo, nothing on record).
  final ProfileChange? change;
}

class LearnFromPilot {
  /// [catalog] is null without the universe data: undo still works, a fit
  /// or a blueprint is declined.
  LearnFromPilot({required PilotProfileRepository repository, required ProfileCatalog? catalog})
    : _repo = repository,
      _catalog = catalog;

  final PilotProfileRepository _repo;
  final ProfileCatalog? _catalog;

  static const _noCorpus = 'I need the universe data installed for that. Check the Lore settings.';

  Future<LearnOutcome> learn(
    ProfileStatement statement, {
    required ChangeSource source,
    String? utterance,
  }) async {
    Future<LearnOutcome> record(List<ProfileEdit> edits, String summary, String reply) async {
      final change = await _repo.apply(
        edits,
        source: source,
        utterance: utterance,
        summary: summary,
      );
      return LearnOutcome(reply, change: change);
    }

    final pilot = await _repo.snapshot();
    switch (statement) {
      case UndoLast():
        final last = await _repo.lastChange();
        if (last == null) return const LearnOutcome('Nothing to undo.');
        return switch (await _repo.undo(last.id)) {
          UndoResult.undone => LearnOutcome('Undone: ${last.summary}.'),
          UndoResult.changedSince => LearnOutcome(
            "I can't undo ${last.summary}: something changed it since.",
          ),
          UndoResult.alreadyUndone || UndoResult.notFound => const LearnOutcome('Nothing to undo.'),
        };

      case Unresolved(:final what):
        return LearnOutcome(_askBack(what));

      case ShipBought(:final ship):
        final had = pilot.shipsOf(ship.id).length;
        return record(
          [AddShip(shipId: ship.id, name: ship.name)],
          '${_a(ship.name)} ${ship.name} added',
          had == 0
              ? 'Noted: you own ${_a(ship.name)} ${ship.name}.'
              : "Noted: another ${ship.name}, that's ${had + 1} in your hangar.",
        );

      case ShipSold(:final ship):
        final owned = pilot.shipsOf(ship.id);
        if (owned.isEmpty) return LearnOutcome("You don't have ${_a(ship.name)} ${ship.name} on record.");
        return record(
          [RemoveShip(owned.first.id)],
          '${ship.name} removed',
          owned.length == 1
              ? 'Noted: the ${ship.name} is out of your hangar.'
              : 'Noted: removed the ${ship.name} added last, ${owned.length - 1} left.',
        );

      case PartsFitted(:final item, :final count, :final ship):
        return _fit(pilot, item, count, ship, record);

      case CargoGained(:final commodity, :final scu, :final total, :final place):
        final edit = ChangeCargo(
          commodityId: commodity.id,
          name: commodity.name,
          add: total ? null : scu,
          set: total ? scu : null,
          locationId: place?.id,
          locationName: place?.name,
        );
        final at = place == null ? '' : ' at ${place.name}';
        if (total) {
          return record(
            [edit],
            '${_scu(scu)} of ${commodity.name}$at',
            'Noted: ${_scu(scu)} of ${commodity.name}$at.',
          );
        }
        final after = pilot.scuOf(commodity.id) + scu;
        return record(
          [edit],
          '${_scu(scu)} of ${commodity.name} added',
          'Noted: ${_scu(scu)} of ${commodity.name}$at, ${_scu(after)} in total.',
        );

      case CargoSold(:final commodity, :final scu):
        final holds = [for (final c in pilot.cargo) if (c.commodityId == commodity.id) c]
          // What wasn't placed goes first, then the biggest hold.
          ..sort((a, b) {
            if ((a.locationId == null) != (b.locationId == null)) {
              return a.locationId == null ? -1 : 1;
            }
            return b.scu.compareTo(a.scu);
          });
        final held = holds.fold<double>(0, (a, c) => a + c.scu);
        if (held <= 0) return LearnOutcome("You don't have any ${commodity.name} on record.");
        final selling = scu == null || scu >= held ? held : scu;
        var left = selling;
        final edits = <ProfileEdit>[];
        for (final h in holds) {
          if (left <= 0) break;
          final take = left < h.scu ? left : h.scu;
          edits.add(
            ChangeCargo(
              commodityId: commodity.id,
              name: commodity.name,
              add: -take,
              locationId: h.locationId,
              locationName: h.locationName,
            ),
          );
          left -= take;
        }
        final remaining = held - selling;
        final reply = scu != null && scu > held
            ? 'You only had ${_scu(held)} of ${commodity.name} on record, so that is all of it now.'
            : remaining <= 0
            ? 'Noted: all ${_scu(held)} of ${commodity.name} gone.'
            : 'Noted: ${_scu(selling)} of ${commodity.name} gone, ${_scu(remaining)} left.';
        return record(edits, '${_scu(selling)} of ${commodity.name} removed', reply);

      case ItemGained(:final item, :final count):
        final after = pilot.countOf(item.id) + count;
        return record(
          [ChangeItem(itemId: item.id, name: item.name, delta: count)],
          '${_count(count, item.name)} added',
          'Noted: ${_count(count, item.name)}${after == count ? '' : ', $after in total'}.',
        );

      case ItemLost(:final item, :final count):
        final held = pilot.countOf(item.id);
        if (held == 0) return LearnOutcome("You don't have ${_a(item.name)} ${item.name} on record.");
        final gone = count == null || count > held ? held : count;
        // Taken from wherever they're kept, those with no place first.
        final edits = <ProfileEdit>[];
        var left = gone;
        for (final i in [...pilot.inventory.where((i) => i.itemId == item.id)]
          ..sort((a, b) => (a.locationId == null ? 0 : 1) - (b.locationId == null ? 0 : 1))) {
          if (left <= 0) break;
          final take = i.quantity < left ? i.quantity : left;
          edits.add(ChangeItem(
            itemId: item.id,
            name: item.name,
            delta: -take,
            locationId: i.locationId,
            locationName: i.locationName,
          ));
          left -= take;
        }
        return record(
          edits,
          '${_count(gone, item.name)} removed',
          held - gone == 0
              ? 'Noted: no ${_plural(item.name)} left.'
              : 'Noted: ${_count(gone, item.name)} gone, ${held - gone} left.',
        );

      case BlueprintGained(:final target):
        final catalog = _catalog;
        if (catalog == null) return const LearnOutcome(_noCorpus);
        final blueprints = await catalog.blueprintsFor(target);
        if (blueprints.isEmpty) {
          return LearnOutcome("I don't know a blueprint for the ${target.name}.");
        }
        final fresh = [for (final b in blueprints) if (!pilot.hasBlueprint(b.id)) b];
        if (fresh.isEmpty) return LearnOutcome('You already have the ${target.name} blueprint.');
        return record(
          [AddBlueprints(fresh)],
          'the ${target.name} blueprint added',
          'Noted: the ${target.name} blueprint.',
        );
    }
  }

  Future<LearnOutcome> _fit(
    PilotSnapshot pilot,
    EntityRef item,
    int count,
    EntityRef ship,
    Future<LearnOutcome> Function(List<ProfileEdit>, String, String) record,
  ) async {
    final owned = pilot.shipsOf(ship.id);
    if (owned.isEmpty) {
      return LearnOutcome(
        "You don't have ${_a(ship.name)} ${ship.name} on record yet. "
        'Tell me when you get one, like "I bought ${_a(ship.name)} ${ship.name}".',
      );
    }
    final target = owned.first;
    final catalog = _catalog;
    if (catalog == null) return const LearnOutcome(_noCorpus);
    final spec = (await catalog.items([item.id]))[item.id];
    if (spec == null) return LearnOutcome("I don't know where the ${item.name} fits.");
    // The ship as the pilot has it: a mount they swapped brings its own slots.
    final slots = await resolveLoadout(catalog, ship.id, pilot.fittedOn(target.id));
    final ports = [for (final s in slots) s.port];
    final effective = {
      for (final s in slots)
        if (s.itemId != null) s.port.path: s.itemId!,
    };
    final current = await catalog.items(effective.values.toSet());
    final chosen = choosePorts(ports, effective, current, spec, count);
    if (chosen.isEmpty) {
      final already = ports.where((p) => effective[p.path] == spec.id).length;
      return LearnOutcome(already > 0
          ? 'Your ${ship.name} already has ${_count(already, spec.name)}.'
          : "The ${item.name} doesn't fit any free port of the ${ship.name}.");
    }
    final replaced = <String, int>{};
    for (final p in chosen) {
      final was = current[effective[p.path]]?.name;
      if (was != null) replaced[was] = (replaced[was] ?? 0) + 1;
    }
    final which = owned.length > 1 ? ' (the one added last)' : '';
    final instead = replaced.isEmpty
        ? ''
        : ', replacing ${[for (final e in replaced.entries) _count(e.value, e.key)].join(' and ')}';
    final short = chosen.length < count ? ' Only ${chosen.length} fit.' : '';
    return record(
      [
        FitParts(
          ownedShipId: target.id,
          parts: [
            for (final p in chosen) (portPath: p.path, itemId: spec.id, itemName: spec.name),
          ],
        ),
      ],
      '${_count(chosen.length, spec.name)} fitted to the ${ship.name}',
      'Noted: ${_count(chosen.length, spec.name)} on your ${ship.name}$which$instead.$short',
    );
  }

  static String _askBack(String what) => switch (what) {
    'amount' => 'How much? Say it in SCU, like "I mined 32 SCU of Quantainium".',
    'ship' => 'I couldn\'t tell which ship. Say its name, like "I bought a Gladius".',
    'commodity' => 'I couldn\'t tell which commodity. Say its name, like "I mined 32 SCU of Iron".',
    'part' => 'I couldn\'t tell which part. Say its name, like "I put a Bulwark on my Gladius".',
    'blueprint' =>
      'I couldn\'t tell which blueprint. Say what it makes, like "I got the Killshot Rifle blueprint".',
    _ => 'Which $what? Say its full name.',
  };
}

/// The ports [item] goes into, [count] at most, in the order a pilot means
/// them: first where a part of the same type is now ([effective], a port's
/// fitted-or-stock part; "two Panther Repeaters" replace the two guns, not a
/// gun mount), then empty ones, then the rest. Only editable ports that take
/// it and don't already hold it.
List<PortSpec> choosePorts(
  List<PortSpec> ports,
  Map<String, String> effective,
  Map<String, ItemSpec> current,
  ItemSpec item,
  int count,
) {
  int rank(PortSpec p) {
    final now = current[effective[p.path]];
    if (now == null) return effective[p.path] == null ? 1 : 2;
    return now.type == item.type ? 0 : 2;
  }

  // A mount whose own slot takes the part is never the port meant: "a
  // Gatling on my Gladius" goes in the gun slot, not in place of the gimbal.
  bool slotBelowTakesIt(PortSpec p) =>
      ports.any((c) => c.parentPath == p.path && c.accepts(item));
  final fitting = [
    for (final p in ports)
      if (p.editable && p.accepts(item) && effective[p.path] != item.id && !slotBelowTakesIt(p))
        p,
  ];
  final order = {for (var i = 0; i < fitting.length; i++) fitting[i].path: i};
  fitting.sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    return byRank != 0 ? byRank : order[a.path]!.compareTo(order[b.path]!);
  });
  return fitting.take(count).toList();
}

String _a(String name) => 'AEIOU'.contains(name.isEmpty ? '' : name[0].toUpperCase()) ? 'an' : 'a';

String _plural(String name) => name.endsWith('s') ? name : '${name}s';

/// "a CF-337 Panther Repeater", "2 CF-337 Panther Repeaters".
String _count(int n, String name) => n == 1 ? '${_a(name)} $name' : '$n ${_plural(name)}';

String _scu(double scu) => '${formatMeasureNumber(scu)} SCU';
