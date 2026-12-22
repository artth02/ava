/// A [PersonaPack] in use: picks the line to say for a slot.
///
/// Rules every pick follows, so a persona never wears thin:
/// - a line is never the one said last for that slot;
/// - the address ("boss") is used about one time in [kAddressOneIn], never
///   twice in a row, and never when the pilot turned it off (empty);
/// - a line whose placeholders can't all be filled is not said (null: the
///   caller falls back to the standard line), never "{n}" read aloud;
/// - a lore answer's facts are never touched: the frame only adds a lead-in
///   sentence or ends the answer differently.
library;

import 'dart:math';

import '../telemetry/spoken_warnings.dart';
import 'persona_pack.dart';

/// The address is used one time in this many.
const int kAddressOneIn = 4;

/// A lore answer gets a frame one time in this many.
const int kLoreFrameOneIn = 3;

/// The longest lore answer that is framed: a short one reads as a remark, a
/// long one as a report.
const int kLoreFrameMaxLength = 160;

class Persona {
  Persona(this.pack, {String? address, Random? random})
      : address = (address ?? pack.address).trim(),
        _random = random ?? Random();

  final PersonaPack pack;

  /// What the pilot is called; empty means never.
  final String address;
  final Random _random;

  final Map<String, String> _last = {};
  bool _lastAddressed = false;
  bool _lastFramed = false;

  /// The line for [action] (after a read-back keyed [readBackKey], when the
  /// run matched one), or null when the pack has none for it.
  String? command(String action, {String? readBackKey}) {
    final lines = pack.commands[action];
    if (lines == null) return null;
    final set = (readBackKey == null ? null : lines.readBacks[readBackKey]) ?? lines.all;
    if (set == null) return null;
    return _say('command:$action:${readBackKey ?? '*'}', set);
  }

  /// The line for a [SmallTalk] kind's `name`.
  String? smallTalk(String kind) {
    final set = pack.smallTalk[kind];
    return set == null ? null : _say('smallTalk:$kind', set);
  }

  /// The line for [warning], worded for its tone; null for a warning the
  /// pack leaves as it is (the destination guide, for one).
  String? warning(SpokenWarning warning) {
    final slot = _warningSlot(warning.key);
    if (slot == null) return null;
    final tones = (warning.level >= 2 ? pack.warnings['$slot:2'] : null) ?? pack.warnings[slot];
    if (tones == null) return null;
    final set = _toneSet(tones, warning.tone);
    return set == null ? null : _say('warning:$slot:${warning.level}:${warning.tone.name}', set, args: warning.args);
  }

  /// [text] ("Noted: another Gladius, that's 2.") with its lead replaced;
  /// what was noted stays word for word. Null when [text] isn't a note.
  String? noted(String text) {
    const lead = 'Noted: ';
    if (!text.startsWith(lead) || text.length == lead.length) return null;
    final said = _say('noted', pack.noted);
    if (said == null) return null;
    return '$said ${_capitalize(text.substring(lead.length))}';
  }

  /// [answer] with a lead-in sentence or a different ending, now and then;
  /// the answer itself is never reworded. Null when it is left as it is.
  String? frameLore(String answer) {
    if (!_fitsFrame(answer)) return null;
    if (_lastFramed || _random.nextInt(kLoreFrameOneIn) != 0) {
      _lastFramed = false;
      return null;
    }
    final String? framed;
    if (_random.nextBool()) {
      final lead = _say('lore:lead', pack.lore.leadIns);
      framed = lead == null ? null : '$lead $answer';
    } else {
      final tag = _say('lore:tag', pack.lore.tags, capitalize: false);
      framed = tag == null ? null : '${answer.substring(0, answer.length - 1)}$tag';
    }
    _lastFramed = framed != null;
    return framed;
  }

  static bool _fitsFrame(String answer) =>
      answer.length <= kLoreFrameMaxLength &&
      answer.endsWith('.') &&
      !answer.contains('\n') &&
      !answer.contains('?') &&
      // One sentence: a full stop inside means a second one.
      !RegExp(r'\.\s').hasMatch(answer);

  String? _say(String slot, LineSet set, {Map<String, String> args = const {}, bool capitalize = true}) {
    final addressed = address.isNotEmpty &&
        set.addressed.isNotEmpty &&
        !_lastAddressed &&
        _random.nextInt(kAddressOneIn) == 0;
    final pool = addressed ? set.addressed : set.plain;
    final last = _last[slot];
    final fresh = pool.length > 1 ? [for (final l in pool) if (l != last) l] : pool;
    final template = fresh[_random.nextInt(fresh.length)];
    final line = _fill(template, args, capitalize);
    if (line == null) return null;
    _last[slot] = template;
    _lastAddressed = addressed;
    return line;
  }

  /// [template] with `{address}` and [args] put in, or null when a
  /// placeholder is left.
  String? _fill(String template, Map<String, String> args, bool capitalize) {
    var line = template.replaceAll('{address}', address);
    for (final MapEntry(:key, :value) in args.entries) {
      line = line.replaceAll('{$key}', value);
    }
    if (line.contains('{') || line.contains('}')) return null;
    return capitalize ? _capitalize(line) : line;
  }

  static String _capitalize(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  /// The slot a [WarningKey] is worded under, or null for one left as is.
  static String? _warningSlot(WarningKey key) => switch (key) {
        WarningKey.hydrogen || WarningKey.quantumFuel => 'fuel',
        WarningKey.shieldFault ||
        WarningKey.powerFault ||
        WarningKey.weaponFault ||
        WarningKey.thrusterFault ||
        WarningKey.coolingFault ||
        WarningKey.quantumFault ||
        WarningKey.radarFault =>
          'fault',
        WarningKey.tooCold || WarningKey.tooHot => 'temperature',
        WarningKey.destination => null,
        _ => key.name,
      };

  /// The lines for [tone], else the nearest tone the slot has.
  static LineSet? _toneSet(Map<WarningTone, LineSet> tones, WarningTone tone) {
    final order = switch (tone) {
      WarningTone.calm => const [WarningTone.calm, WarningTone.concerned, WarningTone.sharp],
      WarningTone.concerned => const [WarningTone.concerned, WarningTone.calm, WarningTone.sharp],
      WarningTone.sharp => const [WarningTone.sharp, WarningTone.concerned, WarningTone.calm],
    };
    for (final t in order) {
      if (tones[t] case final set?) return set;
    }
    return null;
  }
}
