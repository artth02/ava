import 'intent_catalog.dart';

/// A sherpa-onnx hotwords file body: one phrase per line, optional `:score`.
///
/// Boosting the command vocabulary + every ship name in the transducer's
/// `modified_beam_search` makes the decoder favour a valid command over a
/// phonetically-similar free-text guess.
///
/// Phrases are upper-cased to match the LibriSpeech-style token set of the
/// bundled English transducer; everything downstream lower-cases anyway.
String buildSttHotwords(
  List<IntentSpec> catalog,
  Iterable<String> callWords, {
  double keywordScore = 2.0,
  double callWordScore = 2.5,
}) {
  final lines = <String>{};
  for (final spec in catalog) {
    for (final kw in spec.keywords) {
      final phrase = _clean(kw);
      if (phrase.isNotEmpty) lines.add('$phrase :$keywordScore');
    }
  }
  for (final w in callWords) {
    final phrase = _clean(w);
    if (phrase.isNotEmpty) lines.add('$phrase :$callWordScore');
  }
  return lines.join('\n');
}

/// Words any English speech model already gets right: left out of
/// [whisperVocabulary], which is for the words it doesn't know.
const _commonWords = {
  'the', 'a', 'an', 'and', 'or', 'of', 'to', 'in', 'on', 'off', 'up', 'down', 'at', 'for', 'with',
  'all', 'my', 'me', 'it', 'is', 'be', 'go', 'get', 'set', 'turn', 'open', 'close', 'lock', 'unlock',
  'start', 'stop', 'full', 'max', 'more', 'less', 'next', 'last', 'back', 'front', 'left', 'right',
  'light', 'lights', 'door', 'doors', 'power', 'ship', 'land', 'mode', 'toggle', 'raise', 'lower',
  'fire', 'launch', 'drop', 'pop', 'release', 'deploy', 'reset', 'balance', 'even', 'level',
  'levels', 'ready', 'take', 'boot', 'shut', 'look', 'area', 'target', 'clear', 'cycle', 'pin',
  'nearest', 'hostile', 'increase', 'decrease', 'reduce', 'divert', 'engines', 'engine', 'weapons',
  'weapon', 'shields', 'shield', 'gear', 'wings', 'fold', 'unfold', 'retract', 'request',
  'permission', 'landing', 'takeoff', 'chat', 'global', 'inventory', 'personal', 'backpack',
  'throw', 'grenade', 'reload', 'holster', 'night', 'vision', 'brake', 'space', 'boost', 'burn',
  'throttle', 'cruise', 'control', 'automatic', 'hover', 'scan', 'scanning', 'scanner', 'ping',
  'pulse', 'mining', 'salvage', 'jump', 'drive', 'spool', 'flight', 'one', 'two', 'three', 'mark',
  'assistant', 'computer', 'copilot', 'co', 'pilot', 'jam', 'noise', 'flare', 'flares', 'mobi',
};

/// The command words an English speech model is likely to miss or spell its
/// own way. Kept by hand: most of the catalogue is plain English
/// ("turn on the lights") that whisper already gets right, and a prompt
/// spent on it biases nothing.
const kWhisperJargon = [
  'quantum', 'VTOL', 'MobiGlas', 'decoy', 'chaff', 'countermeasures', 'gimbal', 'ATC',
  'afterburner', 'autoland', 'comms', 'salvage', 'tractor beam', 'scanner', 'missiles',
  'power plant', 'coolers', 'self destruct', 'eject', 'headlamp', 'multitool',
];

/// The words whisper should expect that ordinary English wouldn't give it:
/// ship names and nicknames (one word each, the uncommon ones), then
/// [kWhisperJargon] last, since whisper keeps the end of a prompt that runs
/// long. [catalog] is unused today; it stays so a catalogue word can join
/// once measured.
List<String> whisperVocabulary(List<IntentSpec> catalog, Iterable<String> callWords) {
  final ships = <String>{};
  for (final w in callWords) {
    for (final word in _clean(w).toLowerCase().split(' ')) {
      if (word.length >= 4 && !_commonWords.contains(word)) ships.add(word);
    }
  }
  final jargon = {for (final j in kWhisperJargon) j.toLowerCase()};
  return [
    for (final s in ships.toList()..sort())
      if (!jargon.contains(s)) s[0].toUpperCase() + s.substring(1),
    ...kWhisperJargon,
  ];
}

/// The prompt the app sends whisper: "AVA" and [kWhisperJargon] only.
/// Measured on real voice (2026-10-19, 21 labelled clips, game audio on):
/// word error rate 46.5% → 25.1%, intent 16/21 → 20/21, decode time about
/// the same; the full [buildWhisperPrompt] with ship names did no better
/// (28.6%, 20/21) for a longer prompt.
String whisperJargonPrompt() => ['AVA', ...kWhisperJargon].join(', ');

/// Whisper's initial prompt: [whisperVocabulary] as a comma list, at most
/// [maxChars] long (about 150 tokens of whisper's 224), keeping the end,
/// and always opening on "AVA" so the call word is spelled one way.
String buildWhisperPrompt(
  List<IntentSpec> catalog,
  Iterable<String> callWords, {
  int maxChars = 600,
}) {
  final words = whisperVocabulary(catalog, callWords);
  final kept = <String>[];
  var length = 'AVA'.length;
  for (final w in words.reversed) {
    if (length + w.length + 2 > maxChars) break;
    kept.add(w);
    length += w.length + 2;
  }
  return ['AVA', ...kept.reversed].join(', ');
}

String _clean(String s) => s
    .toUpperCase()
    .replaceAll(RegExp(r"[^A-Z0-9 ]"), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
