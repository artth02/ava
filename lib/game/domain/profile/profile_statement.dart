/// The pilot telling A.V.A about their own progress ("I bought a Gladius",
/// "I mined 32 SCU of Quantainium", "I put two Panther Repeaters on my
/// Arrow", "scratch that"), read into a [ProfileStatement]. Pure: the names
/// come already resolved ([EntityHit]s from `EntityIndex`), and nothing that
/// isn't named is ever guessed — a statement about something A.V.A couldn't
/// place is [Unresolved], and a wish or a plan ("I want a Gladius", "I'm
/// going to sell my iron") is no statement at all.
library;

import '../../../core/text/normalize.dart';
import '../lore/lore_entities.dart';
import '../lore/question_parser.dart' show isQuestionShaped;

sealed class ProfileStatement {
  const ProfileStatement();
}

class ShipBought extends ProfileStatement {
  const ShipBought(this.ship);
  final EntityRef ship;
}

class ShipSold extends ProfileStatement {
  const ShipSold(this.ship);
  final EntityRef ship;
}

class PartsFitted extends ProfileStatement {
  const PartsFitted({required this.item, required this.count, required this.ship});
  final EntityRef item;
  final int count;
  final EntityRef ship;
}

/// Cargo gained ([scu] more), or held ([total]: "I have 64 SCU of …").
class CargoGained extends ProfileStatement {
  const CargoGained({required this.commodity, required this.scu, this.total = false, this.place});
  final EntityRef commodity;
  final double scu;
  final bool total;
  final EntityRef? place;
}

/// Cargo sold or lost: [scu] of it, or all of it when null.
class CargoSold extends ProfileStatement {
  const CargoSold({required this.commodity, this.scu});
  final EntityRef commodity;
  final double? scu;
}

class ItemGained extends ProfileStatement {
  const ItemGained({required this.item, required this.count});
  final EntityRef item;
  final int count;
}

/// [count] of them, or every one when null.
class ItemLost extends ProfileStatement {
  const ItemLost({required this.item, this.count});
  final EntityRef item;
  final int? count;
}

/// The blueprint of [target]: a blueprint by its own name, or the item it
/// makes.
class BlueprintGained extends ProfileStatement {
  const BlueprintGained(this.target);
  final EntityRef target;
}

/// "Scratch that": undo the last change.
class UndoLast extends ProfileStatement {
  const UndoLast();
}

/// Clearly about the pilot's own things, but naming nothing A.V.A knows
/// ([what]: "ship", "amount" …) — asked back, never stored.
class Unresolved extends ProfileStatement {
  const Unresolved(this.what);
  final String what;
}

final _undo = RegExp(
  r'^(?:(?:no|nope) )?(?:that s wrong|that is wrong|thats wrong|scratch that|forget that|'
  r'undo that|undo|take that back|that was wrong)$',
);

/// A wish, a plan or a condition — never a fact to store.
final _notDone = RegExp(
  r'\b(?:want|wanna|going to|gonna|ll|will|need|planning|plan to|plan on|'
  r'should|would|could|might|thinking|about to|if|when|hope|wish|may|let me|lets)\b',
);

final _firstPerson = RegExp(r'^(?:(?:ok|okay|so|and|also|well|hey|yeah) )*(?:i|we|i ve|we ve)\b');

final _fitVerbs = RegExp(r'\b(?:put|installed|fitted|mounted|equipped|swapped in|slotted|added)\b');
final _onto = RegExp(r'\b(?:on|onto|in|into|to) (?:my|the|our)\b');
final _sellVerbs = RegExp(
  r'\b(?:sold|melted|scrapped|traded|gave away|lost|dropped|used|spent|dumped)\b',
);
final _gainVerbs = RegExp(
  r'\b(?:bought|got|own|have|purchased|pledged|picked up|claimed|mined|'
  r'loaded|collected|harvested|refined|found|looted|received|crafted|earned|unlocked|learned|'
  r'grabbed|scavenged|salvaged)\b',
);
final _cargoCue = RegExp(r'\b(?:scu|units?|cargo|boxes?|crates?)\b');
final _blueprintCue = RegExp(r'\bblueprints?\b');

/// A ship is only gone when it was sold or melted: a destroyed one is
/// claimed back.
final _shipGone = RegExp(r'\b(?:sold|melted|scrapped|traded|gave away)\b');

/// "I have 64 SCU" is a total; "I got / mined 32 SCU" is more of it.
final _holding = RegExp(r'\b(?:have|ve got|now got)\b');
final _gainedJustNow = RegExp(
  r'\bhave (?:just )?(?:mined|bought|found|collected|loaded|got|picked)\b',
);

const _numberWords = {
  'a': 1,
  'an': 1,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'twenty': 20,
  'thirty': 30,
  'forty': 40,
  'fifty': 50,
  'hundred': 100,
  'couple': 2,
  'pair': 2,
};

final _digits = RegExp(r'\b(\d+(?:\.\d+)?)\b');

/// A number said in [text] before [before] (the name's position): digits
/// first ("32"), else a number word ("two"); null when there is none.
double? _amount(String text, {int? before}) {
  final scope = before == null ? text : text.substring(0, before);
  final digits = _digits.allMatches(scope).lastOrNull;
  if (digits != null) return double.parse(digits.group(1)!);
  final words = scope.split(' ').where((w) => w.isNotEmpty).toList();
  for (final w in words.reversed) {
    final n = _numberWords[w];
    if (n != null) return n.toDouble();
  }
  return null;
}

/// Reads [text] (the utterance with its call word already removed) with its
/// resolved [hits]; null when it isn't the pilot stating something they did
/// or have.
ProfileStatement? parseProfileStatement(String text, List<EntityHit> hits) {
  final n = normalizeName(text);
  if (n.isEmpty) return null;
  if (_undo.hasMatch(n)) return const UndoLast();
  if (isQuestionShaped(text) || !_firstPerson.hasMatch(n) || _notDone.hasMatch(n)) return null;

  EntityHit? first(EntityKind kind) => hits.where((h) => h.ref.kind == kind).firstOrNull;
  // A family or group ("hornet": 16 variants) is no one thing to store.
  bool vague(EntityHit h) => h.family != null && h.ref.id == h.family;
  final ship = first(EntityKind.ship);
  final item = first(EntityKind.item);
  final commodity = first(EntityKind.commodity);
  final blueprint = first(EntityKind.blueprint);
  final place = first(EntityKind.location);
  int at(EntityHit h) {
    final i = n.indexOf(normalizeName(h.matchedText));
    return i < 0 ? n.length : i;
  }

  final gaining = _gainVerbs.hasMatch(n);
  final losing = _sellVerbs.hasMatch(n);

  if (_blueprintCue.hasMatch(n) && gaining) {
    final target = blueprint ?? item;
    if (target == null) return const Unresolved('blueprint');
    return vague(target) ? Unresolved(target.ref.name) : BlueprintGained(target.ref);
  }

  if (_fitVerbs.hasMatch(n) && _onto.hasMatch(n)) {
    if (item == null || ship == null) return Unresolved(item == null ? 'part' : 'ship');
    if (vague(item)) return Unresolved(item.ref.name);
    if (vague(ship)) return Unresolved(ship.ref.name);
    final count = _amount(n, before: at(item))?.round() ?? 1;
    return PartsFitted(item: item.ref, count: count < 1 ? 1 : count, ship: ship.ref);
  }

  if (commodity != null && (gaining || losing)) {
    final scu = _amount(n, before: at(commodity));
    if (losing) return CargoSold(commodity: commodity.ref, scu: scu);
    if (scu == null) return const Unresolved('amount');
    return CargoGained(
      commodity: commodity.ref,
      scu: scu,
      total: _holding.hasMatch(n) && !_gainedJustNow.hasMatch(n),
      place: place?.ref,
    );
  }

  if (ship != null && (gaining || _shipGone.hasMatch(n))) {
    if (vague(ship)) return Unresolved(ship.ref.name);
    return _shipGone.hasMatch(n) ? ShipSold(ship.ref) : ShipBought(ship.ref);
  }

  if (item != null && (gaining || losing)) {
    if (vague(item)) return Unresolved(item.ref.name);
    final count = _amount(n, before: at(item))?.round();
    return losing
        ? ItemLost(item: item.ref, count: count)
        : ItemGained(item: item.ref, count: count == null || count < 1 ? 1 : count);
  }

  // Plainly about their own things, naming nothing A.V.A knows.
  if ((gaining || losing) && (_cargoCue.hasMatch(n) || RegExp(r'\bships?\b').hasMatch(n))) {
    return Unresolved(_cargoCue.hasMatch(n) ? 'commodity' : 'ship');
  }
  return null;
}
