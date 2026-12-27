/// What is worth telling the pilot about a place before they get there: who
/// holds it, whether any law reaches it, bad air, heat, cold, storms
/// (`assets/game/data/sc_destinations.json`, written by
/// `tool/lore/build_destinations.dart`; lines in `docs/sdk-telemetry-plan.md`
/// 9.7). A place the file doesn't know is said nothing about, never guessed.
library;

import 'dart:convert';

import '../../../core/text/normalize.dart';
import 'live_focus.dart';

class DestinationSystem {
  const DestinationSystem({required this.name, required this.space, required this.policed});

  final String name;

  /// How it is said: "unclaimed space".
  final String space;
  final bool policed;
}

class DestinationNote {
  const DestinationNote({
    required this.name,
    required this.system,
    this.aliases = const [],
    this.holder,
    this.localLaw = false,
    this.badAir = false,
    this.climate,
    this.danger,
  });

  final String name;
  final String system;
  final List<String> aliases;

  /// An outlaw gang that holds it.
  final String? holder;

  /// A local authority, not the system's: nothing is said about law.
  final bool localLaw;
  final bool badAir;

  /// `hot` or `cold`.
  final String? climate;

  /// "violent storms".
  final String? danger;
}

class DestinationGuide {
  DestinationGuide(Iterable<DestinationSystem> systems, Iterable<DestinationNote> notes)
      : _systems = {for (final s in systems) normalizeName(s.name): s} {
    for (final note in notes) {
      if (!_systems.containsKey(normalizeName(note.system))) {
        throw FormatException('Destination "${note.name}" is in an unknown system "${note.system}"');
      }
      for (final name in [note.name, ...note.aliases]) {
        // The first wins: the file lists the star map's places before the hand-written ones.
        _byName.putIfAbsent(normalizeName(name), () => note);
      }
    }
  }

  factory DestinationGuide.fromJson(String source) {
    final root = jsonDecode(source);
    if (root is! Map<String, dynamic> || root['systems'] is! List || root['places'] is! List) {
      throw const FormatException('sc_destinations.json: expected {"systems": [...], "places": [...]}');
    }
    String text(Map<String, dynamic> m, String key) {
      final v = m[key];
      if (v is! String) throw FormatException('sc_destinations.json: "$key" must be text in $m');
      return v;
    }

    return DestinationGuide([
      for (final m in (root['systems'] as List).cast<Map<String, dynamic>>())
        DestinationSystem(name: text(m, 'name'), space: text(m, 'space'), policed: m['policed'] == true),
    ], [
      for (final m in (root['places'] as List).cast<Map<String, dynamic>>())
        DestinationNote(
          name: text(m, 'name'),
          system: text(m, 'system'),
          aliases: [for (final a in (m['aliases'] as List? ?? const [])) a as String],
          holder: m['holder'] as String?,
          localLaw: m['law'] == 'local',
          badAir: m['air'] == 'bad',
          climate: m['climate'] as String?,
          danger: m['danger'] as String?,
        ),
    ]);
  }

  /// A system's name without a trailing "System", as [normalizeName] writes it.
  static String _bare(String name) => normalizeName(name).replaceFirst(RegExp(r'\s+system$'), '');

  /// No notes: nothing is said about any destination.
  DestinationGuide.none() : _systems = const {};

  final Map<String, DestinationSystem> _systems;
  final Map<String, DestinationNote> _byName = {};

  bool get isEmpty => _byName.isEmpty;

  /// The most that is said in one go.
  static const int kMostSaid = 3;

  /// What to say about [destination], most important first; empty when there
  /// is nothing to say or the place is not known. [fromSystem] is where the
  /// pilot is, [crimeStat] their wanted level, [hull] the ship's percent.
  List<String> lines(String destination, {String? fromSystem, int? crimeStat, int? hull}) {
    final note = _byName[normalizeName(destination)];
    if (note == null) return const [];
    final system = _systems[normalizeName(note.system)]!;
    final name = note.name;
    final out = <String>[];

    // The game calls the pilot's system "Nyx System" (`NyxSolarSystem`), the file "Nyx".
    if (fromSystem != null && _bare(fromSystem) != _bare(system.name)) {
      // Said with the place: "into Nyx" alone never told the pilot which place it was.
      final isSystem = normalizeName(name) == normalizeName(system.name);
      out.add(isSystem
          ? 'That takes you into ${system.name}, ${system.space}.'
          : 'That takes you to $name, in ${system.name}, ${system.space}.');
    }
    final damaged = hull != null && hull < kHullWarn;
    if (note.holder != null) {
      out.add('$name is ${note.holder} territory.');
    } else if (!note.localLaw && !system.policed) {
      out.add(damaged ? 'Hull at $hull, and no law there.' : 'No law at $name.');
    } else if (!note.localLaw && system.policed && (crimeStat ?? 0) > 0) {
      out.add("You're wanted, and $name is policed.");
    }
    if (note.badAir) out.add('$name has bad air. Helmet on.');
    if (note.danger != null) out.add('$name has ${note.danger}.');
    if (note.climate != null) out.add('$name is ${note.climate}. Check your armor.');
    return out.take(kMostSaid).toList();
  }
}
