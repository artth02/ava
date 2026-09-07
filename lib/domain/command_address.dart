import 'entities/voice_intent.dart';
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
  'oi', 'ei', 'ola', 'opa', 'alo', 'e ai', 'escuta',
};

/// Require the utterance to be `[a ship name / generic word] + [a command]`.
///
/// The call is the run of 1–3 leading words (or everything before an early
/// comma) that [lexicon] recognises; longest match wins. A transcript with no
/// recognised call returns [AddressParse.notAddressed] and must be ignored.
AddressParse parseAddressedCommand(
  String transcript, {
  required IntentLanguage language,
  required ShipLexicon lexicon,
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
    final r = _parseFrom(words.sublist(drop), language, lexicon);
    if (r.addressed) return r;
  }
  return AddressParse.notAddressed;
}

AddressParse _parseFrom(
  List<String> rest,
  IntentLanguage language,
  ShipLexicon lexicon,
) {
  if (rest.length < 2) return AddressParse.notAddressed;

  final joined = rest.join(' ');

  // An early comma is an explicit call boundary.
  final comma = joined.indexOf(',');
  if (comma > 0) {
    final call = joined.substring(0, comma).trim();
    final command = joined.substring(comma + 1).replaceAll(',', ' ').trim();
    if (command.isNotEmpty && lexicon.isCall(call, language)) {
      return AddressParse(addressed: true, call: call, command: command);
    }
    return AddressParse.notAddressed;
  }

  // No comma: try the longest leading call (3 → 1 words), leaving ≥1 for the
  // command.
  final maxTake = rest.length - 1 < 3 ? rest.length - 1 : 3;
  for (var take = maxTake; take >= 1; take--) {
    final call = rest.sublist(0, take).join(' ');
    if (lexicon.isCall(call, language)) {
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
    word.toLowerCase().replaceAll(RegExp(r'[^a-zÀ-ſ ]'), '').trim();

bool _isFiller(String word) => _fillers.contains(_bareWord(word));
