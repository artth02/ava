/// A persona as data: the lines A.V.A says in one voice of character, read
/// from a JSON file bundled with the app (`assets/game/data/persona_*.json`).
///
/// A pack never holds facts. It holds wording for the few places where A.V.A
/// speaks for itself: command confirmations, small talk, warnings, "Noted"
/// and the frame around a lore answer. What a lore answer says is built by
/// the lore pipeline and is never touched.
///
/// Every list of lines is plain strings. A line that starts with `@` is an
/// *addressed* line (it uses `{address}`, the pilot's call sign); every other
/// line is *plain*. A slot needs [kMinPlainLines] plain lines, so a persona can
/// always be heard without the address; a warning said sharply needs one.
library;

import 'dart:convert';

import '../../../domain/entities/tts_voice.dart' show kTtsPitchMax, kTtsPitchMin, kTtsSpeedMax, kTtsSpeedMin;
import '../telemetry/spoken_warnings.dart';

/// Plain lines a slot must have (the address is a seasoning, never the point).
const int kMinPlainLines = 2;

/// The marker of an addressed line in a pack file.
const String kAddressedMark = '@';

/// The lines of one slot.
class LineSet {
  LineSet({required this.plain, this.addressed = const []}) {
    if (plain.isEmpty) throw const FormatException('A line set needs plain lines');
  }

  final List<String> plain;

  /// Lines using `{address}`; may be empty.
  final List<String> addressed;

  /// Reads a JSON array of strings: `@` marks an addressed line.
  /// [minPlain] is how many plain lines [slot] must have.
  factory LineSet.fromJson(Object? json, String slot, {int minPlain = kMinPlainLines}) {
    if (json is! List || json.any((e) => e is! String)) {
      throw FormatException('Persona slot "$slot" must be a list of strings');
    }
    final plain = <String>[];
    final addressed = <String>[];
    for (final line in json.cast<String>()) {
      if (line.trim().isEmpty) throw FormatException('Persona slot "$slot" has an empty line');
      if (line.startsWith(kAddressedMark)) {
        final text = line.substring(1);
        if (!text.contains('{address}')) {
          throw FormatException('Persona slot "$slot": addressed line without {address}: $line');
        }
        addressed.add(text);
      } else {
        if (line.contains('{address}')) {
          throw FormatException('Persona slot "$slot": plain line uses {address}: $line');
        }
        plain.add(line);
      }
    }
    if (plain.length < minPlain) {
      throw FormatException('Persona slot "$slot" needs $minPlain plain lines, has ${plain.length}');
    }
    return LineSet(plain: plain, addressed: addressed);
  }
}

/// A command's lines: [all] for any run, [readBacks] for a read-back of what
/// was asked, keyed by the first phrase of the catalogue's read-back
/// (`IntentSpec.readBacks`: "down", "power off", …).
class CommandLines {
  CommandLines({this.all, this.readBacks = const {}}) {
    if (all == null && readBacks.isEmpty) {
      throw const FormatException('A command needs lines');
    }
  }

  final LineSet? all;
  final Map<String, LineSet> readBacks;
}

class PersonaVoiceTuning {
  const PersonaVoiceTuning({this.speed = 1.0, this.pitch = 0.0});

  /// Multiplies the pilot's speed setting.
  final double speed;

  /// Semitones added to the pilot's pitch setting.
  final double pitch;
}

/// The frame around a short lore answer.
class LoreFrame {
  const LoreFrame({required this.leadIns, required this.tags});

  /// Whole sentences said before the answer.
  final LineSet leadIns;

  /// Said in place of the answer's final full stop: ", if you ask me."
  final LineSet tags;
}

class PersonaPack {
  PersonaPack({
    required this.id,
    required this.label,
    required this.summary,
    required this.address,
    required this.voice,
    required this.commands,
    required this.smallTalk,
    required this.warnings,
    required this.noted,
    required this.lore,
    this.callWords = const [],
  }) {
    if (id.isEmpty) throw const FormatException('A persona needs an id');
  }

  final String id;
  final String label;
  final String summary;

  /// What the pilot is called by default ("boss"); the pilot can change it.
  final String address;
  final PersonaVoiceTuning voice;

  /// By `IntentSpec.action`.
  final Map<String, CommandLines> commands;

  /// By `SmallTalk.name`.
  final Map<String, LineSet> smallTalk;

  /// By warning slot ("shields", "shields:2", "fuel"): a set per tone.
  final Map<String, Map<WarningTone, LineSet>> warnings;

  /// What the pilot may call A.V.A by while this persona is on (its name),
  /// besides the call words every install has.
  final List<String> callWords;

  /// What "Noted:" becomes.
  final LineSet noted;
  final LoreFrame lore;

  static List<String> _callWords(Object? json) {
    if (json == null) return const [];
    if (json is! List || json.any((e) => e is! String || e.trim().isEmpty)) {
      throw const FormatException('Persona callWords must be a list of words');
    }
    return json.cast<String>().map((w) => w.trim()).toList(growable: false);
  }

  /// Throws [FormatException] on anything malformed: a pack is bundled, so a
  /// bad one is a bug to see at once, not to hide.
  factory PersonaPack.fromJson(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (e) {
      throw FormatException('Persona pack is not JSON: ${e.message}');
    }
    if (decoded is! Map<String, Object?>) throw const FormatException('Persona pack must be an object');
    final Map<String, Object?> root = decoded;
    String text(String key) {
      final v = root[key];
      if (v is! String || v.trim().isEmpty) throw FormatException('Persona pack needs "$key"');
      return v;
    }

    final voice = root['voice'];
    var tuning = const PersonaVoiceTuning();
    if (voice is Map<String, Object?>) {
      final speed = (voice['speed'] as num?)?.toDouble() ?? 1.0;
      final pitch = (voice['pitch'] as num?)?.toDouble() ?? 0.0;
      if (speed < kTtsSpeedMin || speed > kTtsSpeedMax) throw FormatException('Persona voice speed $speed is out of range');
      if (pitch < kTtsPitchMin || pitch > kTtsPitchMax) throw FormatException('Persona voice pitch $pitch is out of range');
      tuning = PersonaVoiceTuning(speed: speed, pitch: pitch);
    }

    Map<String, Object?> section(String key) {
      final v = root[key];
      if (v is! Map<String, Object?>) throw FormatException('Persona pack needs "$key"');
      return v;
    }

    final commands = <String, CommandLines>{};
    for (final MapEntry(:key, :value) in section('commands').entries) {
      if (value is List) {
        commands[key] = CommandLines(all: LineSet.fromJson(value, 'commands.$key'));
      } else if (value is Map<String, Object?>) {
        final readBacks = <String, LineSet>{};
        LineSet? all;
        for (final MapEntry(key: phrase, value: lines) in value.entries) {
          final set = LineSet.fromJson(lines, 'commands.$key.$phrase');
          if (phrase == '*') {
            all = set;
          } else {
            readBacks[phrase] = set;
          }
        }
        commands[key] = CommandLines(all: all, readBacks: readBacks);
      } else {
        throw FormatException('Persona command "$key" must be lines or read-backs');
      }
    }

    final smallTalk = {
      for (final MapEntry(:key, :value) in section('smallTalk').entries) key: LineSet.fromJson(value, 'smallTalk.$key'),
    };

    final warnings = <String, Map<WarningTone, LineSet>>{};
    for (final MapEntry(:key, :value) in section('warnings').entries) {
      if (value is! Map<String, Object?>) throw FormatException('Persona warning "$key" must name tones');
      final tones = <WarningTone, LineSet>{};
      for (final MapEntry(key: toneName, value: lines) in value.entries) {
        final tone = WarningTone.values.where((t) => t.name == toneName).firstOrNull;
        if (tone == null) throw FormatException('Persona warning "$key" has an unknown tone "$toneName"');
        // A sharp line is an order: one is enough, and it never uses the address.
        tones[tone] = LineSet.fromJson(lines, 'warnings.$key.$toneName',
            minPlain: tone == WarningTone.sharp ? 1 : kMinPlainLines);
        if (tone == WarningTone.sharp && tones[tone]!.addressed.isNotEmpty) {
          throw FormatException('Persona warning "$key": a sharp line never uses the address');
        }
      }
      if (tones.isEmpty) throw FormatException('Persona warning "$key" has no lines');
      warnings[key] = tones;
    }

    final lore = section('lore');
    return PersonaPack(
      id: text('id'),
      label: text('label'),
      summary: text('summary'),
      address: text('address'),
      voice: tuning,
      commands: commands,
      smallTalk: smallTalk,
      warnings: warnings,
      callWords: _callWords(root['callWords']),
      noted: LineSet.fromJson(root['noted'], 'noted'),
      lore: LoreFrame(
        leadIns: LineSet.fromJson(lore['leadIns'], 'lore.leadIns'),
        tags: LineSet.fromJson(lore['tags'], 'lore.tags'),
      ),
    );
  }
}
