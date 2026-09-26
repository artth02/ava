/// Pure routing decision for one utterance — session continuation, lore, or
/// command — before any of the three actually runs (`docs/lore-rag-plan.md`
/// §5). Questions never become keystrokes, imperatives never become chat.
library;

import '../usecases/execute_voice_command.dart';
import '../utterance_outcome.dart';

sealed class Route {
  const Route();
}

class SessionRoute extends Route {
  const SessionRoute();
}

class LoreRoute extends Route {
  const LoreRoute();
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
/// corpus or command lookup; otherwise, with lore on, a question or the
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
}) {
  if (sessionPending) return const SessionRoute();
  if (isHelpQuestion) return const HelpRoute();
  if (loreEnabled && (questionShaped || isLocationStatement)) return const LoreRoute();
  if (commandsEnabled) return const CommandRoute();
  if (loreEnabled && hasEntityHit) return const LoreRoute();
  return const IgnoredRoute(IgnoreReason.noCommandsEnabled);
}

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
