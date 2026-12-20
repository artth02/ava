/// Which armor the pilot has on, read from `Game.log` (the telemetry service
/// doesn't report it). Only the matched facts are kept, in memory.
library;

import '../loadout/personal_loadout.dart';

/// Per slot: the game's class name of the piece, or null when it was taken
/// off. A slot the log hasn't spoken of is absent: unknown.
typedef WornGear = Map<BodySlot, String?>;

const Map<String, BodySlot> _ports = {
  'Armor_Undersuit': BodySlot.undersuit,
  'Armor_Helmet': BodySlot.helmet,
  'Armor_Torso': BodySlot.core,
  'Armor_Arms': BodySlot.arms,
  'Armor_Legs': BodySlot.legs,
  'Armor_Backpack': BodySlot.backpack,
  'backpack': BodySlot.backpack,
};

// The login names the pilot's character; gear lines name whose they are, so
// another player's are never taken for the pilot's.
final _character = RegExp(r'<AccountLoginCharacterStatus_Character> .* name (\S+) - ');
final _attached = RegExp(
    r'<AttachmentReceived> Player\[([^\]]*)\] Attachment\[[^,\]]+, ([^,\]]+), (\d+)\] Status\[persistent\] Port\[(\w+)\]');
// Taking a piece off is not a detach in the log: it is the piece being stored.
final _stored = RegExp(r"<StoreItem> .*?\[(\d+)\] by '([^']*)'");

/// Feed it the log's lines in order.
class WornGearReader {
  final Set<String> _pilot = {};
  final Map<BodySlot, ({String className, String id})?> _worn = {};

  WornGear get worn => {for (final slot in _worn.entries) slot.key: slot.value?.className};

  void add(String line) {
    if (_character.firstMatch(line) case final m?) {
      _pilot.add(m[1]!);
    } else if (_attached.firstMatch(line) case final m?) {
      final slot = _ports[m[4]];
      if (slot == null || !_pilot.contains(m[1])) return;
      // Another undersuit is another outfit (a respawn, the loading screen's
      // stand-in): what goes over it is logged again.
      if (slot == BodySlot.undersuit && _worn[slot]?.id != m[3]) _worn.clear();
      _worn[slot] = (className: m[2]!, id: m[3]!);
    } else if (_stored.firstMatch(line) case final m?) {
      if (!_pilot.contains(m[2])) return;
      for (final slot in _worn.keys.toList()) {
        if (_worn[slot]?.id == m[1]) _worn[slot] = null;
      }
    }
  }
}
