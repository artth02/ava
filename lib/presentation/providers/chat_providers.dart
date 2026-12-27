import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;

import '../../core/trace/command_trace.dart';
import '../../game/domain/entities/keybind.dart';
import '../../game/domain/lore/lore_reply.dart';
import '../../game/domain/lore/lore_session.dart';
import '../../game/domain/spoken_form.dart';
import '../../game/domain/utterance_outcome.dart';
import 'game_data_providers.dart';

/// Two identical utterances this close together are one utterance heard
/// twice (the streaming path emits an early *and* an endpoint transcript):
/// `CommandRunner` doesn't run the repeat, and the chat doesn't show it.
const kUtteranceRepeatWindow = Duration(milliseconds: 1500);

/// Most messages the chat keeps; older ones scroll away for good.
const kChatMaxMessages = 200;

enum ChatInput { voice, typed }

/// One balloon in the main page's chat: what the pilot said or typed, and
/// everything A.V.A answered: lore replies, command feedback, notes.
sealed class ChatMessage {
  ChatMessage({DateTime? at}) : at = at ?? DateTime.now();

  final DateTime at;
}

class PilotMessage extends ChatMessage {
  PilotMessage(this.text, {required this.via, super.at});

  final String text;
  final ChatInput via;
}

/// A lore (or help) turn's reply, asks and offers included. [question] is
/// what the trace dialog shows above it.
class AvaAnswer extends ChatMessage {
  AvaAnswer({required this.question, required this.reply, super.at});

  final String question;
  final LoreReply reply;
}

enum CommandFeedbackStatus {
  /// A keystroke was injected.
  executed,

  /// Recognised and resolved, but injection was withheld (game not
  /// running/focused).
  notInjected,

  /// Parsed as a command attempt that didn't run: not understood, under
  /// confidence, disabled, unbound.
  failed,

  /// Addressed, but nothing could handle it ([CommandFeedback.ignored] says
  /// why).
  ignored,
}

/// What a command attempt did: the feedback the old last-command card showed,
/// one balloon per attempt.
class CommandFeedback extends ChatMessage {
  CommandFeedback({
    required this.status,
    required this.label,
    required this.trace,
    this.keys = const [],
    this.notPressed = const [],
    this.ignored,
    this.reply,
    super.at,
  }) : assert((status == CommandFeedbackStatus.ignored) == (ignored != null),
            'an ignored attempt, and only one, carries its reason');

  final CommandFeedbackStatus status;

  /// English label(s) of what ran (a chain's clauses joined with " · "), or
  /// the outcome message of an attempt that didn't.
  final String label;
  final CommandTrace trace;

  /// The chords sent (or withheld), in press order.
  final List<Keybind> keys;

  /// The chords a recognised command would have pressed but didn't.
  final List<Keybind> notPressed;

  final IgnoreReason? ignored;

  /// The confirmation line for a command that ran, said aloud or not.
  final String? reply;
}

/// What A.V.A learned (or couldn't) about the pilot's own things, said back
/// as it was noted ("Noted: you own a Gladius."). [changeId] is the
/// recorded change its Undo button takes back; null when nothing was stored
/// (an ask back, "nothing to undo", an undo's own confirmation).
class LearnedFact extends ChatMessage {
  LearnedFact(this.text, {this.changeId, super.at});

  final String text;
  final String? changeId;
}

/// A profile question ("what ships do I own?") answered from what the pilot
/// told A.V.A.
class ProfileAnswer extends ChatMessage {
  ProfileAnswer(this.text, {super.at});

  final String text;
}

/// A warning about the running game, said unprompted. Shown and replayed as
/// any line of A.V.A's.
class LiveWarningSaid extends ProfileAnswer {
  LiveWarningSaid(super.text, {super.at});
}

/// What A.V.A says aloud for [message]; null when it has nothing to say (the
/// pilot's own words, a note, a command that didn't run).
String? spokenLineOf(ChatMessage message) => switch (message) {
      AvaAnswer(:final reply) => spokenForm(reply.answer),
      ProfileAnswer(:final text) => spokenForm(text),
      LearnedFact(:final text) => spokenForm(text),
      CommandFeedback(:final reply) => reply,
      PilotMessage() || AvaNote() => null,
    };

/// A.V.A explaining a silence: why nothing ran, or that a pending question is
/// still waiting for its answer.
sealed class AvaNote extends ChatMessage {
  AvaNote({super.at});
}

/// Typed text with no call word while lore is off: nothing can take it.
class NeedsCallWordNote extends AvaNote {
  NeedsCallWordNote({super.at});
}

/// A question A.V.A couldn't answer: [cause] says why, as it stood when it
/// was asked. The newest one follows the present state and offers the fix.
class LoreUnavailableNote extends AvaNote {
  LoreUnavailableNote(this.cause, {super.at});

  final GameDataAvailability cause;

  /// The question was answered after all, once the data was in.
  bool answered = false;
}

/// A new game version's data came in while A.V.A was running, and how much it
/// added.
class GameDataUpdatedNote extends AvaNote {
  GameDataUpdatedNote({
    required this.gameVersion,
    required this.ships,
    required this.items,
    required this.blueprints,
    super.at,
  });

  final String gameVersion;
  final int ships;
  final int items;
  final int blueprints;
}

/// The pilot's message didn't answer the pending ask ([pending]).
class StillWaitingNote extends AvaNote {
  StillWaitingNote(this.pending, {super.at});

  final LoreSessionState pending;
}

final chatLogProvider =
    NotifierProvider<ChatLog, List<ChatMessage>>(ChatLog.new);

class ChatLog extends Notifier<List<ChatMessage>> {
  @override
  List<ChatMessage> build() => const [];

  void add(ChatMessage message) {
    if (message is PilotMessage && _repeats(message)) return;
    final next = [...state, message];
    state = next.length > kChatMaxMessages
        ? next.sublist(next.length - kChatMaxMessages)
        : next;
  }

  /// The same words as the last thing the pilot said, just now.
  bool _repeats(PilotMessage message) {
    for (final m in state.reversed) {
      if (m is PilotMessage) {
        return m.text == message.text &&
            message.at.difference(m.at) < kUtteranceRepeatWindow;
      }
    }
    return false;
  }
}

/// The main page's sections, picked from the dock at its foot: the
/// Assistant (the wordmark, the conversation and the ask field), the pilot's
/// Hangar, what the game reports right now, their personal loadouts and the log
/// stream.
enum HomeSection { assistant, hangar, live, loadout, logs }

/// Which section fills the main page; starts on the Assistant every launch.
final homeSectionProvider =
    StateProvider<HomeSection>((_) => HomeSection.assistant);
