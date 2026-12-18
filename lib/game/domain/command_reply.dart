import 'dart:math';

import 'intent_catalog.dart';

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
    if (phrases.any((p) => heard.contains(' ${_words(p).join(' ')} '))) return lines;
  }
  return spec.replies;
}

/// Picks one confirmation per run so A.V.A doesn't say the same words every
/// time: any of [replyLinesFor]'s lines but the one it said last for that
/// command (a command with one line always says it).
class ReplyPicker {
  ReplyPicker({Random? random}) : _random = random ?? Random();

  final Random _random;
  final Map<String, String> _lastSaid = {};

  String pick(IntentSpec spec, String said) {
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
