/// Questions about the pilot's own things, answered from their profile:
/// "what ships do I own?", "what's on my Gladius?", "how much Quantainium do
/// I have?", "what are my blueprints?", "what cargo do I have?", and a ship
/// asked about itself ("Gladius, what's your loadout?" when the pilot owns
/// a Gladius). Null means it isn't one (or the profile has nothing to add:
/// "what's on my Gladius?" for a Gladius not on record is the stock
/// loadout, a lore answer).
library;

import '../../../core/text/normalize.dart';
import '../lore/lore_entities.dart';
import '../lore/question_parser.dart' show isQuestionShaped;
import '../loadout/loadout.dart';
import 'pilot_profile.dart';
import 'profile_catalog.dart';

final _aboutMe = RegExp(r'\b(?:my|i|me|mine|we|our|us)\b');
final _blueprintWords = RegExp(r'\bblueprints?\b');
final _shipsWords = RegExp(r'\b(?:ships|fleet|hangar|how many ships|which ships|what ships)\b');
final _loadoutWords = RegExp(r'\b(?:on my|on your|fitted|loadout|equipped|components?|weapons|guns|'
    r'shields?|power plants?|coolers?|quantum drives?|what does (?:my|your) \w+ have|parts)\b');
final _amountWords = RegExp(r'\b(?:how much|how many|do i have|have i got|do we have|my)\b');
final _tradeWords = RegExp(r'\b(?:sell|sold|buy|price|prices|worth|cost|where)\b');
final _cargoWords = RegExp(r'\b(?:cargo|carrying|hauling|haul|hold)\b');
final _inventoryWords = RegExp(r'\b(?:inventory|items|gear|stuff)\b');

/// The item types a loadout answer lists — the ones pilots swap.
const _loadoutTypes = [
  'WeaponGun', 'MissileLauncher', 'Missile', 'Shield', 'PowerPlant', 'Cooler', 'QuantumDrive',
];

class ProfileQuestions {
  const ProfileQuestions(this._catalog);

  final ProfileCatalog _catalog;

  Future<String?> answer(String text, List<EntityHit> hits, PilotSnapshot pilot,
      {String? addressedShipId}) async {
    if (!isQuestionShaped(text)) return null;
    final n = normalizeName(text);
    bool vague(EntityHit h) => h.family != null && h.ref.id == h.family;
    EntityHit? first(EntityKind kind) =>
        hits.where((h) => h.ref.kind == kind && !vague(h)).firstOrNull;
    final ship = first(EntityKind.ship);
    final item = first(EntityKind.item);
    final commodity = first(EntityKind.commodity);
    final blueprint = first(EntityKind.blueprint);

    // "Gladius, what's your loadout?": the ship the pilot owns, about itself.
    final addressed = addressedShipId != null && RegExp(r'\byour\b').hasMatch(n)
        ? pilot.shipsOf(addressedShipId).firstOrNull
        : null;
    if (addressed != null && _loadoutWords.hasMatch(n)) return _loadout(addressed, pilot);

    if (!_aboutMe.hasMatch(n)) return null;

    if (_blueprintWords.hasMatch(n)) {
      final target = blueprint ?? item;
      if (target != null) {
        final all = await _catalog.blueprintsFor(target.ref);
        if (all.isEmpty) return "I don't know a blueprint for the ${target.ref.name}.";
        return all.any((b) => pilot.hasBlueprint(b.id))
            ? 'Yes, you have the ${target.ref.name} blueprint.'
            : "You don't have the ${target.ref.name} blueprint on record.";
      }
      // With none on record, the lore answer (how many there are, how to tell
      // me) says it better.
      if (pilot.blueprints.isEmpty) return null;
      final names = [for (final b in pilot.blueprints) b.name]..sort();
      return names.length == 1
          ? 'You have the ${names.single} blueprint.'
          : 'You have ${names.length} blueprints: ${_join(names)}.';
    }

    if (ship != null && _loadoutWords.hasMatch(n)) {
      final owned = pilot.shipsOf(ship.ref.id).firstOrNull;
      return owned == null ? null : _loadout(owned, pilot);
    }

    if (_shipsWords.hasMatch(n) && ship == null) {
      if (pilot.ships.isEmpty) {
        return "You haven't told me about any ships yet. Say \"I bought a Gladius\" and I'll remember.";
      }
      final byName = <String, int>{};
      for (final s in pilot.ships) {
        byName[s.name] = (byName[s.name] ?? 0) + 1;
      }
      return 'You own ${_join([for (final e in byName.entries) _count(e.value, e.key)])}.';
    }

    if (commodity != null && _amountWords.hasMatch(n) && !_tradeWords.hasMatch(n)) {
      final holds = [for (final c in pilot.cargo) if (c.commodityId == commodity.ref.id) c];
      if (holds.isEmpty) return "You don't have any ${commodity.ref.name} on record.";
      final total = holds.fold<double>(0, (a, c) => a + c.scu);
      final placed = [
        for (final h in holds)
          if (h.locationName != null) '${_scu(h.scu)} at ${h.locationName}',
      ];
      return 'You have ${_scu(total)} of ${commodity.ref.name}'
          '${placed.isEmpty ? '' : ' (${_join(placed)})'}.';
    }

    if (item != null && _amountWords.hasMatch(n) && !_tradeWords.hasMatch(n)) {
      final held = pilot.countOf(item.ref.id);
      return held == 0
          ? "You don't have ${_a(item.ref.name)} ${item.ref.name} on record."
          : 'You have ${_count(held, item.ref.name)}.';
    }

    if (_cargoWords.hasMatch(n)) {
      if (pilot.cargo.isEmpty) {
        return "You haven't told me about any cargo. Say \"I mined 32 SCU of Iron\" and I'll keep count.";
      }
      final totals = <String, double>{};
      for (final c in pilot.cargo) {
        totals[c.name] = (totals[c.name] ?? 0) + c.scu;
      }
      return 'You have ${_join([for (final e in totals.entries) '${_scu(e.value)} of ${e.key}'])}.';
    }

    if (_inventoryWords.hasMatch(n)) {
      if (pilot.inventory.isEmpty) return "You haven't told me about any items yet.";
      return 'You have ${_join([for (final i in pilot.inventory) _count(i.quantity, i.name)])}.';
    }
    return null;
  }

  /// "Your 64 SCU would fetch about 1,408,000 aUEC at …" — for a sell
  /// question about cargo the pilot has on record; null otherwise.
  Future<String?> sellWorth(String commodityId, PilotSnapshot pilot) async {
    final scu = pilot.scuOf(commodityId);
    if (scu <= 0) return null;
    final best = await _catalog.bestSellPrice(commodityId);
    if (best == null) return null;
    return 'Your ${_scu(scu)} would fetch about ${_aUec(scu * best.price)} at ${best.where}.';
  }

  /// What's on one of the pilot's ships: stock, with what they fitted in
  /// its place (a fitted part replaces its port's whole subtree).
  Future<String> _loadout(OwnedShip ship, PilotSnapshot pilot) async {
    final ports = await _catalog.shipPorts(ship.shipId);
    final fitted = {for (final f in pilot.fittingsOf(ship.id)) f.portPath: f};
    bool underFitted(PortSpec p) => fitted.keys.any((f) => p.path.startsWith('$f/'));
    final held = <({String itemId, bool yours})>[
      for (final p in ports)
        if (!underFitted(p))
          if (fitted[p.path] case final f?)
            (itemId: f.itemId, yours: true)
          else if (p.stockItemId case final stock?)
            (itemId: stock, yours: false),
    ];
    final specs = await _catalog.items({for (final h in held) h.itemId});
    final counts = <(String, bool), int>{};
    final typeOf = <(String, bool), String>{};
    for (final h in held) {
      final spec = specs[h.itemId];
      if (spec == null || !_loadoutTypes.contains(spec.type)) continue;
      final key = (spec.name, h.yours);
      counts[key] = (counts[key] ?? 0) + 1;
      typeOf[key] = spec.type;
    }
    if (counts.isEmpty) return 'I have no parts on record for your ${ship.name}.';
    final keys = counts.keys.toList()
      ..sort((a, b) {
        final byType = _loadoutTypes.indexOf(typeOf[a]!).compareTo(_loadoutTypes.indexOf(typeOf[b]!));
        if (byType != 0) return byType;
        final byName = a.$1.compareTo(b.$1);
        // Stock before the pilot's own of the same part.
        return byName != 0 ? byName : (a.$2 ? 1 : 0).compareTo(b.$2 ? 1 : 0);
      });
    final parts = [
      for (final k in keys) '${_count(counts[k]!, k.$1)}${k.$2 ? ' (yours)' : ''}',
    ];
    return 'Your ${ship.name} has ${_join(parts)}.';
  }
}

String _a(String name) => 'AEIOU'.contains(name.isEmpty ? '' : name[0].toUpperCase()) ? 'an' : 'a';

String _count(int n, String name) =>
    n == 1 ? '${_a(name)} $name' : '$n ${name.endsWith('s') ? name : '${name}s'}';

String _join(List<String> parts) => parts.length <= 1
    ? parts.join()
    : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';

String _scu(double scu) => '${formatMeasureNumber(scu)} SCU';

String _aUec(double v) => '${formatMeasureNumber(v.roundToDouble())} aUEC';
