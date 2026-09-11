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

String _clean(String s) => s
    .toUpperCase()
    .replaceAll(RegExp(r"[^A-Z0-9 ]"), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
