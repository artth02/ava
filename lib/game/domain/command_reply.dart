import 'dart:math';

import 'intent_catalog.dart';
import 'persona/persona.dart';

/// The lines A.V.A may say for [spec] after hearing [said]: the first
/// [IntentSpec.readBacks] entry whose words [said] holds, else
/// [IntentSpec.replies].
///
/// A read-back repeats what the pilot asked ("gear down" → "Gear down."), the
/// way a co-pilot acknowledges an instruction. A toggle's plain replies never
/// claim the state it ends in: A.V.A presses the key, it can't see the ship.
List<String> replyLinesFor(IntentSpec spec, String said) {
  final heard = ' ${_words(said).join(' ')} ';
  for (final (phrases, lines) in spec.readBacks) {
    if (_heardAny(heard, phrases)) return lines;
  }
  return spec.replies;
}

/// The key of the read-back [replyLinesFor] would use for [said]: the first
/// phrase of its entry in [IntentSpec.readBacks] ("down", "power off"), or
/// null when none matches. A persona keys its read-back lines by it.
String? readBackKeyFor(IntentSpec spec, String said) {
  final heard = ' ${_words(said).join(' ')} ';
  for (final (phrases, _) in spec.readBacks) {
    if (_heardAny(heard, phrases)) return phrases.first;
  }
  return null;
}

bool _heardAny(String heard, List<String> phrases) =>
    phrases.any((p) => heard.contains(' ${_words(p).join(' ')} '));

/// Picks one confirmation per run so A.V.A doesn't say the same words every
/// time: any of [replyLinesFor]'s lines but the one it said last for that
/// command (a command with one line always says it).
///
/// With a persona on ([persona] returns one) its own line for the command
/// is said instead, when it has one; the catalogue's lines stay the fallback,
/// so a command a persona doesn't word is still confirmed.
class ReplyPicker {
  ReplyPicker({Random? random, this.persona}) : _random = random ?? Random();

  final Random _random;

  /// The persona in use right now, or null for the standard lines.
  final Persona? Function()? persona;
  final Map<String, String> _lastSaid = {};

  String pick(IntentSpec spec, String said) {
    final themed = persona?.call()?.command(spec.action, readBackKey: readBackKeyFor(spec, said));
    if (themed != null) return themed;
    final lines = replyLinesFor(spec, said);
    if (lines.isEmpty) {
      throw StateError('IntentSpec "${spec.action}" has no reply lines');
    }
    final last = _lastSaid[spec.action];
    final fresh = lines.length > 1 ? lines.where((l) => l != last).toList() : lines;
    final line = fresh[_random.nextInt(fresh.length)];
    _lastSaid[spec.action] = line;
    return line;
  }
}

/// Lowercase words, so "Take-off" matches "take off" and "lock" never
/// matches inside "unlock".
List<String> _words(String text) =>
    RegExp(r"[a-z0-9']+").allMatches(text.toLowerCase()).map((m) => m[0]!).toList();
