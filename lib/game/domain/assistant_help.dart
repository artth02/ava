/// "What can you help me with?" — a question about A.V.A itself, not the
/// corpus. Pure text in, pure value out, same shape as `question_parser.dart`
/// (no DB, no Riverpod) but deliberately separate from it: this isn't a lore
/// concept, and mixing it into `QuestionKind` would make every lore consumer
/// (`LoreSession.decide`, `DriftLoreRepository.retrieve`) need to special-case
/// it for no benefit — nothing about it touches the corpus.
library;

import '../../core/text/natural_join.dart';
import 'intent_catalog.dart';

final _helpPattern = RegExp(
  r'^\s*help\s*[.?!]*\s*$|'
  r'\bwhat (?:can|do) you (?:help|do)\b|'
  r'\bhow (?:can|do) you help\b|'
  r'\bwhat commands? (?:do you know|are there|can i use|can you)\b|'
  r'\bwhat can i (?:ask|say)\b',
  caseSensitive: false,
);

/// Narrow on purpose — capability/help phrasing only, not a general
/// chit-chat catch-all (a different, open-ended problem).
bool isHelpQuestion(String text) => _helpPattern.hasMatch(text);

const _kMaxCommandsListed = 8;

/// Builds the capability answer from already-curated data — no new copy
/// invented. [enabledCommands] should already be filtered to what's actually
/// on (`enabledCommandsProvider`); [loreAvailable] gates the lore mention.
String buildHelpAnswer({
  required List<IntentSpec> enabledCommands,
  required bool loreAvailable,
}) {
  final String commandsPart;
  if (enabledCommands.isEmpty) {
    commandsPart = 'No commands are turned on yet — enable them in Game Configuration.';
  } else {
    final labels = [for (final s in enabledCommands) s.label];
    final shown =
        labels.length > _kMaxCommandsListed ? labels.sublist(0, _kMaxCommandsListed) : labels;
    final tail =
        labels.length > _kMaxCommandsListed ? ', and ${labels.length - _kMaxCommandsListed} more' : '';
    commandsPart = 'I can help with ${naturalJoin(shown)}$tail.';
  }
  if (!loreAvailable) return commandsPart;
  return '$commandsPart I can also answer questions about ships, gear and prices, if you ask.';
}
