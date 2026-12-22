import 'ship_lexicon.dart';

/// Result of splitting a transcript into `[call] + [command]`.
class AddressParse {
  const AddressParse({required this.addressed, this.call, this.command = ''});

  /// Whether the transcript opened with a ship name / generic call word.
  final bool addressed;

  /// The recognised call (normalised-ish), for logging. Null when not addressed.
  final String? call;

  /// The command portion to hand the intent parser. Empty when not addressed.
  final String command;

  static const notAddressed = AddressParse(addressed: false);
}

// Optional lead-ins before the call: "hey Percy…", "ok ship…", "A.V.A, …".
const _fillers = <String>{
  'hey', 'ok', 'okay', 'hi', 'hello', 'yo', 'ava', 'a v a',
};

/// Words a request or a question opens on. No ship name starts with one
/// (checked against `sc_ships.json`), so a near spelling starting there is
/// a sentence, not a call.
const _sentenceOpeners = <String>{
  'can', 'could', 'would', 'will', 'please', 'you', 'what', 'whats', 'where', 'when', 'why',
  'how', 'who', 'which', 'is', 'are', 'do', 'does', 'did', 'tell', 'i', 'im', 'we', 'turn',
  'let', 'lets', 'go', 'try', 'any', 'show', 'give', 'list',
};

/// Require the utterance to be `[a ship name / generic word] + [a command]`.
///
/// The call is the run of 1–3 leading words (or everything before an early
/// comma) that [lexicon] recognises; longest match wins. A transcript with no
/// recognised call returns [AddressParse.notAddressed] and must be ignored.
///
/// [exactOnly]: no near spellings. For words that don't need a call, where
/// taking "gear" for a ship's name would cut the command short.
AddressParse parseAddressedCommand(
  String transcript, {
  required ShipLexicon lexicon,
  bool exactOnly = false,
}) {
  final words = transcript
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return AddressParse.notAddressed;

  // How many leading words are fillers ("hey", "ok", "ava", …).
  var fillers = 0;
  while (fillers < words.length && _isFiller(words[fillers])) {
    fillers++;
  }

  // Prefer dropping every filler (so "ava Perseus turn on lights" keeps the
  // real ship name as the call); if that leaves no recognised call, retry
  // keeping the last filler — it may itself be the call ("ava, turn on ship").
  for (final drop in <int>{fillers, if (fillers > 0) fillers - 1}) {
    final r = _parseFrom(words.sublist(drop), lexicon, exactOnly);
    if (r.addressed) return r;
  }
  return _parseTrailing(words, lexicon, exactOnly);
}

/// "Gear down, Thursday": a call said last counts only after a comma, so a
/// sentence that merely ends on "ship" or "computer" is never a command.
AddressParse _parseTrailing(List<String> words, ShipLexicon lexicon, bool exactOnly) {
  final text = words.join(' ');
  final comma = text.lastIndexOf(',');
  if (comma <= 0) return AddressParse.notAddressed;
  final call = text.substring(comma + 1).replaceAll(RegExp(r'[.!?]+$'), '').trim();
  final command =
      text.substring(0, comma).replaceAll(',', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (command.isEmpty || call.isEmpty || call.split(' ').length > 3) {
    return AddressParse.notAddressed;
  }
  if (exactOnly ? lexicon.isExactCall(call) : lexicon.isCall(call)) {
    return AddressParse(addressed: true, call: call, command: command);
  }
  return AddressParse.notAddressed;
}

AddressParse _parseFrom(List<String> rest, ShipLexicon lexicon, bool exactOnly) {
  if (rest.length < 2) return AddressParse.notAddressed;

  final joined = rest.join(' ');

  // An early comma is an explicit call boundary.
  final comma = joined.indexOf(',');
  if (comma > 0) {
    final call = joined.substring(0, comma).trim();
    final command = joined.substring(comma + 1).replaceAll(',', ' ').trim();
    if (command.isNotEmpty && (exactOnly ? lexicon.isExactCall(call) : lexicon.isCall(call))) {
      return AddressParse(addressed: true, call: call, command: command);
    }
    return AddressParse.notAddressed;
  }

  // No comma: try the longest leading call (3 → 1 words), leaving ≥1 for the
  // command.
  // A sentence that opens like a request or a question ("can you turn …",
  // "where can I …") isn't opening on a ship's name: such words only count
  // as an exact call, never as a near spelling of one ("can you turn"
  // once sounded like a three-word ship name).
  final exact = exactOnly || _sentenceOpeners.contains(_bareWord(rest.first));
  final maxTake = rest.length - 1 < 3 ? rest.length - 1 : 3;
  for (var take = maxTake; take >= 1; take--) {
    final call = rest.sublist(0, take).join(' ');
    if (exact ? lexicon.isExactCall(call) : lexicon.isCall(call)) {
      return AddressParse(
        addressed: true,
        call: call,
        command: rest.sublist(take).join(' '),
      );
    }
  }
  return AddressParse.notAddressed;
}

String _bareWord(String word) =>
    word.toLowerCase().replaceAll(RegExp(r'[^a-zà-ÿ ]'), '').trim();

bool _isFiller(String word) => _fillers.contains(_bareWord(word));
