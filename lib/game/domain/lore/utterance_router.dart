/// Pure routing decision for one utterance — session continuation, lore, or
/// command — before any of the three actually runs (`docs/lore-rag-plan.md`
/// §5). Questions never become keystrokes, imperatives never become chat.
library;

import '../../../core/text/normalize.dart';
import '../../../domain/request_frame.dart';
import '../../../domain/small_talk.dart';
import '../intent_catalog.dart';
import '../usecases/execute_voice_command.dart';
import '../utterance_outcome.dart';
import 'exploration.dart' show namesListNoun;
import 'lore_entities.dart';
import 'question_parser.dart';

/// Whether a question spoken without the call word is about the game, so
/// AVA may answer it: it names something in the game data ([hits]), or it
/// is a list ("list some blueprints") or a ranking over one of the game's
/// kinds ("what's the fastest light fighter?") — no one thing named, but
/// game vocabulary. "What's the fastest car?" is neither.
bool namesGameVocabulary(QuestionFrame frame, String text, List<EntityHit> hits) =>
    hits.isNotEmpty ||
    frame.listing != null ||
    (frame.ranking != null && namesListNoun(normalizeName(text)));

/// True when [text] asks to be told something ([isQuestionShaped]), except
/// "show me …" followed by a command's own words that name nothing in the
/// game data: "show me the inventory" opens the inventory, "show me the
/// Gladius" is a question.
bool asksForInfo(String text, List<EntityHit> hits) {
  if (!isQuestionShaped(text)) return false;
  final request = analyzeRequest(text);
  if (request.cue != RequestCue.showMe || hits.isNotEmpty) return true;
  final core = ' ${request.core} ';
  final namesCommand = kIntentCatalog.any(
      (s) => s.keywords.any((k) => core.contains(' ${normalizeName(k)} ')));
  return !namesCommand;
}

sealed class Route {
  const Route();
}

class SessionRoute extends Route {
  const SessionRoute();
}

class LoreRoute extends Route {
  const LoreRoute({this.quiet = false});

  /// Speech that may be meant for someone else: answered only when there is
  /// something to say about it (`AskLore.askIfAnswerable`), never with "I
  /// don't have anything on that".
  final bool quiet;
}

/// Thanks, a greeting, "that's all" (`lib/domain/small_talk.dart`): a short
/// fixed reply.
class SmallTalkRoute extends Route {
  const SmallTalkRoute();
}

/// A question about A.V.A itself ("what can you help me with?"), not the
/// corpus — see `lib/game/domain/assistant_help.dart`.
class HelpRoute extends Route {
  const HelpRoute();
}

class CommandRoute extends Route {
  const CommandRoute();
}

class IgnoredRoute extends Route {
  const IgnoredRoute(this.reason);
  final IgnoreReason reason;
}

/// The first routing decision, before anything has run.
///
/// Priority, first match wins: a pending clarification that claims the
/// utterance ([sessionPending], from `LoreSession.claims`: a slot ask takes
/// anything, an optional "closest spots" offer only a place or a yes/no)
/// wins; otherwise a question about A.V.A itself ("what can you help me
/// with?") always answers, regardless of lore/commands state — it's not a
/// corpus or command lookup; so does small talk ([isSmallTalk]: "thanks",
/// "that's all"); otherwise, with lore on, a question or the
/// pilot saying where they are ("I'm at Lorville") goes to lore; otherwise,
/// if commands are enabled, it's tried as a command (question-shaped or not
/// — with lore off there is nothing else to try); otherwise, with lore on
/// and an entity mentioned, it still goes to lore; otherwise it's ignored.
Route routeUtterance({
  required bool sessionPending,
  required bool loreEnabled,
  required bool questionShaped,
  required bool commandsEnabled,
  bool hasEntityHit = false,
  bool isHelpQuestion = false,
  bool isLocationStatement = false,
  bool isSmallTalk = false,
}) {
  if (sessionPending) return const SessionRoute();
  if (isHelpQuestion) return const HelpRoute();
  if (isSmallTalk) return const SmallTalkRoute();
  if (loreEnabled && (questionShaped || isLocationStatement)) return const LoreRoute();
  if (commandsEnabled) return const CommandRoute();
  if (loreEnabled && hasEntityHit) return const LoreRoute();
  return const IgnoredRoute(IgnoreReason.noCommandsEnabled);
}

/// Routing for speech with no call word, which may be meant for someone
/// else: only lore ever answers it, never a command or help. First match
/// wins:
///  - in a conversation ([inConversation]: a lore turn just happened), what
///    answers the pending ask ([sessionTakes], `LoreSession.claimsUnaddressed`);
///  - a question naming something in the game data ([namesGameData]);
///  - in a conversation, where the pilot is ("I'm in Nyx"), a question
///    that follows up the last answer ("where can I find it?"), or words
///    that point back at it, question-shaped or not ([pointsBack]: "and the
///    Arrow", "the second one");
///  - in a conversation, small talk ([smallTalk]: "thanks", "that's all");
///  - in a conversation, any other question, answered only when there's
///    something to say ([LoreRoute.quiet]).
/// Null: ignored, as before.
Route? routeUnaddressed({
  required bool questionShaped,
  required bool namesGameData,
  required bool inConversation,
  required bool sessionTakes,
  required bool locationStatement,
  required bool followsUp,
  bool pointsBack = false,
  bool smallTalk = false,
}) {
  if (inConversation && sessionTakes) return const SessionRoute();
  if (questionShaped && namesGameData) return const LoreRoute();
  if (!inConversation) return null;
  if (locationStatement || (questionShaped && followsUp) || pointsBack) return const LoreRoute();
  if (smallTalk) return const SmallTalkRoute();
  if (questionShaped) return const LoreRoute(quiet: true);
  return null;
}

/// "Stop", "quiet", "never mind", "hold on": a request to stop talking, opening
/// what was said ("don't stop me now" is not one).
final _hushWords = RegExp(
    r"^\W*(?:(?:ok|okay|ava|a v a|hey)\W+)?(?:stop|quiet|silence|enough|hush|shut up|hold on|wait|"
    r"that s enough|that is enough|be quiet|stop talking|never ?mind|cancel|forget it)\b");

/// Whether what the pilot said while A.V.A was speaking should stop the
/// reply (`SpokenReplyPlayer.interrupts`): a request to stop ("stop", "never
/// mind", "that's all"), anything said with the call word ([addressed]: a
/// command or a question for A.V.A), or a question A.V.A would answer
/// without it ([answeredUnaddressed], from [routeUnaddressed]). Anything
/// else (chatter, a squadmate on comms, noise the speech engine made words
/// of) lets the reply carry on.
bool interruptsReply(
  String text, {
  required bool addressed,
  required bool answeredUnaddressed,
}) =>
    _hushWords.hasMatch(normalizeName(text)) ||
    (smallTalkOf(text)?.endsConversation ?? false) ||
    addressed ||
    answeredUnaddressed;

/// Second-chance routing, after a [CommandRoute] attempt came back
/// unrecognised — a misheard question ("what's my ship's cargo") can look
/// like a failed command before it's given a chance at lore.
bool shouldFallbackToLore({
  required CommandOutcome outcome,
  required bool loreEnabled,
  required bool hasEntityHit,
}) =>
    loreEnabled &&
    hasEntityHit &&
    (outcome == CommandOutcome.parseFailed ||
        outcome == CommandOutcome.lowConfidence);
