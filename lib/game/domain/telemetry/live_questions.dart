/// Questions about right now ("how's my ship?", "is the air breathable
/// here?"), answered from what the game reports. Every pattern is anchored on
/// the pilot, their ship or "here", so a question about the game's data ("how
/// much fuel does a Gladius hold?") is left to lore. A.V.A states what is
/// reported and never that the pilot is safe.
library;

import '../loadout/personal_loadout.dart';
import 'game_telemetry.dart';

enum LiveTopic {
  ship,
  fuel,
  shields,
  hull,
  gear,
  doors,
  where,
  air,
  conditions,
  wearing,
  vitals,
  trip,
  contract,
}

const _my = r'(?:my|our|the)';
const _have = r'(?:do i have|have i got|do we have|have we got|is left|left)';

/// In the order tried: the narrower first.
final Map<LiveTopic, RegExp> _topics = {
  LiveTopic.fuel: RegExp('^(?:how much (?:(?:hydrogen|quantum) )?fuel (?:$_have)'
      '|(?:how is|hows|what is|whats) (?:my|our) (?:(?:hydrogen|quantum) )?fuel'
      '|(?:what is|whats) (?:my|our|the) fuel level)'),
  LiveTopic.shields: RegExp('^(?:how (?:are|is) $_my shields?|hows $_my shields?'
      '|(?:what is|whats|what are) (?:my|our) shields?|(?:are|is) (?:my|our) shields?)'),
  LiveTopic.hull: RegExp('^(?:(?:how is|hows|what is|whats) $_my hull|am i damaged|are we damaged'
      '|is (?:my|our) ship damaged)'),
  LiveTopic.gear: RegExp('^is $_my (?:landing )?gear (?:down|up|out|deployed|retracted)'),
  LiveTopic.doors: RegExp('^are $_my doors (?:open|closed|shut|locked)'),
  LiveTopic.ship: RegExp('^(?:(?:how is|hows) $_my ship|(?:what is|whats) $_my ship status'
      '|ship status|status report)'),
  LiveTopic.wearing: RegExp(r'^(?:what (?:(?:armor|armour|gear) )?(?:am i wearing|do i have on)(?: right now| now)?$'
      r'|what (?:am i|have i got) (?:wearing|on)$)'),
  LiveTopic.air: RegExp(r'^(?:is (?:the air|it) breathable(?: here| out here| outside)?$'
      r'|can i breathe(?: here| out here| outside)?$|is there (?:any )?(?:air|oxygen) (?:here|out here|outside)$'
      r'|can i (?:take off|remove) my helmet|can i take my helmet off|is the air breathable (?:here|outside))'),
  LiveTopic.conditions: RegExp(r'^(?:(?:what are|how are) the conditions(?: here| outside| like)*$'
      r'|(?:what is|whats) the (?:temperature|gravity|pressure|radiation)(?: level)? (?:here|outside)'
      r'|how (?:hot|cold) is it(?: here| outside| out here)?$)'),
  LiveTopic.vitals: RegExp(r'^(?:(?:how is|hows|what is|whats) my (?:health|oxygen|hunger|thirst)'
      r'|how much oxygen (?:do i have|have i got)|how am i doing|am i (?:hurt|hungry|thirsty))'),
  LiveTopic.trip: RegExp(r'^(?:where are we (?:going|heading|headed)|where am i (?:going|heading|headed)'
      r'|how long (?:until|till|before) (?:we |i )?(?:arrive|get there|land)|(?:what is|whats) (?:our|my|the) eta$|eta$)'),
  LiveTopic.where: RegExp(r'^(?:where am i(?: now| right now)?$|where are we(?: now| right now)?$)'),
  LiveTopic.contract: RegExp(r'^(?:(?:what is|whats) my (?:(?:current )?(?:objective|mission|contract))'
      r'|what am i supposed to (?:do|be doing))'),
};

final _wrapper = RegExp(r'^(?:(?:hey|ok|okay|so|and) )?(?:(?:can|could) you )?(?:please )?(?:(?:tell me|do you know) )?');

/// Which live question [text] asks, or null when it isn't one.
LiveTopic? liveTopicOf(String text) {
  final said = text
      .toLowerCase()
      .replaceAll(RegExp("['’]"), '')
      .replaceAll(RegExp('[^a-z0-9]+'), ' ')
      .trim()
      .replaceFirst(_wrapper, '')
      .replaceFirst(RegExp(r' please$'), '')
      // "What I am wearing?" asks what "what am I wearing?" does.
      .replaceFirstMapped(RegExp(r'^what (armor |armour |gear )?(?:i am|im) wearing'),
          (m) => 'what ${m[1] ?? ''}am i wearing')
      .replaceFirst(RegExp(r'^where (?:i am|im)(?= now$| right now$|$)'), 'where am i')
      .replaceFirst(RegExp(r'^where we are(?= now$| right now$|$)'), 'where are we')
      .replaceFirstMapped(RegExp(r'^how much ((?:(?!do )[a-z]+ )*?)(?:i|we) have\b'), (m) => 'how much ${m[1]}do i have')
      .replaceFirstMapped(RegExp(r'^what (?:my|our) (.+) is$'), (m) => 'what is my ${m[1]}');
  for (final MapEntry(key: topic, value: pattern) in _topics.entries) {
    if (pattern.hasMatch(said)) return topic;
  }
  return null;
}

String _list(List<String> items) =>
    items.length < 2 ? items.join() : '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';

const Map<LiveWarning, String> _warningNames = {
  LiveWarning.missile: 'missile',
  LiveWarning.incomingFire: 'incoming fire',
  LiveWarning.proximity: 'proximity',
  LiveWarning.shields: 'shields',
  LiveWarning.power: 'power',
  LiveWarning.weapons: 'weapons',
  LiveWarning.thrusters: 'thrusters',
  LiveWarning.cooling: 'cooling',
  LiveWarning.quantumDrive: 'quantum drive',
  LiveWarning.radar: 'radar',
};

/// "Geist helmet, core, arms and legs, a Sabine undersuit and a Chiron
/// backpack": pieces of one armor set are named together, colour names left
/// out. A name without its slot's word is said whole.
List<String> _outfit(Map<BodySlot, String?> worn) {
  final sets = <String, List<String>>{};
  final rest = <String>[];
  for (final slot in BodySlot.values) {
    final name = worn[slot];
    if (name == null) continue;
    final set = RegExp('^(.+?)(?: Armor)? ${slot.path}\\b', caseSensitive: false).firstMatch(name)?[1];
    if (set == null) {
      rest.add(name);
    } else if (slot == BodySlot.undersuit || slot == BodySlot.backpack) {
      rest.add('${RegExp('^[AEIOU]', caseSensitive: false).hasMatch(set) ? 'an' : 'a'} $set ${slot.path}');
    } else {
      (sets[set] ??= []).add(slot.path);
    }
  }
  return [for (final MapEntry(:key, :value) in sets.entries) '$key ${_list(value)}', ...rest];
}

String _age(Duration age) => switch (age.inMinutes) {
      0 => 'just now',
      1 => 'a minute ago',
      < 60 => '${age.inMinutes} minutes ago',
      < 120 => 'an hour ago',
      _ => '${age.inHours} hours ago',
    };

const _shipTopics = {
  LiveTopic.ship,
  LiveTopic.fuel,
  LiveTopic.shields,
  LiveTopic.hull,
  LiveTopic.gear,
  LiveTopic.doors,
};

/// Whether [topic] can be answered from the ship the pilot was last in.
bool asksAboutShip(LiveTopic topic) => _shipTopics.contains(topic);

/// [lastShip] answers for the ship while the pilot is out of it, [lastSeen]
/// after they left. [worn]: piece names per slot, null for one taken off;
/// empty when unknown.
String answerLive(
  LiveTopic topic,
  LiveState state, {
  Map<BodySlot, String?> worn = const {},
  LiveShip? lastShip,
  Duration lastSeen = Duration.zero,
}) {
  if (state.ship == null && lastShip != null && asksAboutShip(topic)) {
    // No warnings: an old "incoming fire" would only mislead.
    return 'Last seen ${_age(lastSeen)}. ${answerLive(topic, LiveState(ship: lastShip))}';
  }
  final ship = state.ship;
  final pilot = state.pilot;
  final place = state.place;

  String onShip(String Function(LiveShip ship) answer) =>
      ship == null ? "The game doesn't show you in a ship right now." : answer(ship);
  String powered(String what, String? Function(LiveShip ship) answer) => onShip((s) => s.poweredOff
      ? 'Your ship is powered off, so I can\'t read $what.'
      : answer(s) ?? "The game isn't reporting $what right now.");

  switch (topic) {
    case LiveTopic.fuel:
      return powered(
          'fuel',
          (s) => s.hydrogen == null
              ? null
              : 'Hydrogen is at ${s.hydrogen}%${s.quantumFuel == null ? '' : ', quantum at ${s.quantumFuel}%'}.');
    case LiveTopic.shields:
      return powered('shields', (s) => s.shields == null ? null : 'Shields are at ${s.shields}%.');
    case LiveTopic.hull:
      return onShip((s) => s.hull == null ? "The game isn't reporting the hull right now." : 'Hull is at ${s.hull}%.');
    case LiveTopic.gear:
      return onShip((s) => switch (s.gear) {
            GearState.retracted => 'The gear is up.',
            GearState.deploying => 'The gear is coming down.',
            GearState.deployed => 'The gear is down.',
            GearState.retracting => 'The gear is going up.',
            null => "The game isn't reporting the gear right now.",
          });
    case LiveTopic.doors:
      return onShip((s) => s.doorsOpen == null
          ? "The game isn't reporting the doors right now."
          : 'The doors are ${s.doorsOpen! ? 'open' : 'closed'}${s.doorsLocked == true ? ' and locked' : ''}.');
    case LiveTopic.ship:
      return onShip((s) {
        final facts = [
          if (s.hull != null) 'hull ${s.hull}%',
          if (s.shields != null) 'shields ${s.shields}%',
          if (s.hydrogen != null) 'hydrogen ${s.hydrogen}%',
          if (s.quantumFuel != null) 'quantum fuel ${s.quantumFuel}%',
        ];
        final warnings = [
          for (final w in LiveWarning.values)
            if (state.warnings.contains(w)) _warningNames[w]!,
        ];
        return [
          '${s.name}${s.poweredOff ? ', powered off' : ''}${facts.isEmpty ? '' : ': ${facts.join(', ')}'}.',
          if (warnings.isNotEmpty) 'Warnings: ${_list(warnings)}.',
        ].join(' ');
      });
    case LiveTopic.where:
      final names = [?place?.name, ?place?.system];
      return names.isEmpty ? "The game isn't naming where you are." : 'You\'re at ${names.join(', ')}.';
    case LiveTopic.air:
      final breathable = place?.breathable;
      if (breathable == null) return "The game isn't reporting the air here.";
      final temperature = place!.temperature;
      return 'The game reports ${breathable ? 'breathable air' : 'no breathable air'} here'
          '${temperature == null ? '' : ', at $temperature °C'}.';
    case LiveTopic.conditions:
      final facts = [
        if (place?.temperature case final t?) '$t °C',
        if (place?.breathable case final b?) b ? 'breathable air' : 'no breathable air',
        if (place?.gravity case final g?) 'gravity ${g.toStringAsFixed(2)} g',
        if (place?.pressure case final p?) 'pressure ${p.toStringAsFixed(2)} atm',
        if (place?.radiation case final r?) 'radiation ${r.toStringAsFixed(2)}',
      ];
      return facts.isEmpty ? "The game isn't reporting the conditions here." : 'Here: ${facts.join(', ')}.';
    case LiveTopic.wearing:
      if (worn.isEmpty) return "I haven't seen your armor in the game's log yet.";
      final on = _outfit(worn);
      final off = [
        for (final slot in BodySlot.values)
          if (worn.containsKey(slot) && worn[slot] == null) slot.path,
      ];
      return [
        if (on.isNotEmpty) 'You\'re wearing ${_list(on)}.',
        if (off.isNotEmpty) 'Not worn: ${_list(off)}.',
      ].join(' ');
    case LiveTopic.vitals:
      final facts = [
        if (pilot?.health case final v?) 'health $v%',
        if (pilot?.oxygen case final v?) 'oxygen $v%',
        if (pilot?.hunger case final v?) 'hunger $v%',
        if (pilot?.thirst case final v?) 'thirst $v%',
      ];
      return facts.isEmpty ? "The game isn't reporting your vitals." : 'You have ${facts.join(', ')}.';
    case LiveTopic.trip:
      final destination = ship?.destination;
      if (destination == null) return 'No quantum destination is set.';
      final seconds = ship!.secondsToArrival;
      if (seconds == null) return 'You\'re set for $destination.';
      final minutes = (seconds / 60).round();
      final left = seconds < 60 ? '$seconds seconds' : '$minutes ${minutes == 1 ? 'minute' : 'minutes'}';
      return 'About $left to $destination.';
    case LiveTopic.contract:
      final contract = state.contract;
      if (contract == null) return "You're not tracking a contract.";
      return '${contract.title}${contract.objective == null ? '' : ': ${contract.objective}'}.';
  }
}
