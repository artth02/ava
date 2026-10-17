/// What handling one utterance produced — the result `CommandRunner` now
/// exposes instead of a bare `CommandResult?` (`docs/lore-rag-plan.md` §5).
library;

import 'lore/lore_reply.dart';
import 'usecases/execute_voice_command.dart';

enum IgnoreReason { noCallWord, noCommandsEnabled, duplicateLore, loreDisabled, empty }

sealed class UtteranceOutcome {
  const UtteranceOutcome();
}

class CommandRan extends UtteranceOutcome {
  const CommandRan(this.result);
  final CommandResult result;
}

class LoreReplied extends UtteranceOutcome {
  const LoreReplied(this.reply);
  final LoreReply reply;
}

/// The pilot's profile was told something, or asked about ([reply] is what
/// A.V.A said back).
class ProfileReplied extends UtteranceOutcome {
  const ProfileReplied(this.reply);
  final String reply;
}

class Ignored extends UtteranceOutcome {
  const Ignored(this.reason);
  final IgnoreReason reason;
}
