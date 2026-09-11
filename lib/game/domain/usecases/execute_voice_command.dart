import '../../../core/logging/console_log.dart';
import '../../../core/platform/focus_guard.dart';
import '../../../core/platform/input_injector.dart';
import '../../../core/queue/serial_action_queue.dart';
import '../entities/keybind.dart';
import '../../../domain/entities/voice_intent.dart';
import '../intent_catalog.dart';
import '../../../domain/repositories/intent_parser.dart';
import '../repositories/keybind_repository.dart';

enum CommandOutcome {
  executed,
  parseFailed,
  lowConfidence,
  unknownIntent,
  commandDisabled,
  unboundAction,
  notInjectable,
  gameNotFocused,

  /// The same action fired moments ago — treated as a repeat of one utterance
  /// (e.g. a streaming early-fire followed by its endpoint) and not injected.
  duplicate,
}

class CommandResult {
  const CommandResult(
    this.outcome,
    this.message, {
    this.intent,
    this.keybind,
    this.spokenReply,
  });

  final CommandOutcome outcome;

  /// Console-facing summary (English label / failure reason).
  final String message;

  /// Confirmation to speak after a successful injection, in the request's
  /// language. Null unless [didExecute].
  final String? spokenReply;

  final VoiceIntent? intent;
  final Keybind? keybind;

  bool get didExecute => outcome == CommandOutcome.executed;
}

/// Layers 2→4 orchestrator: transcript in, keystroke out.
///
/// Every branch logs to [log] and returns a typed [CommandResult]; nothing is
/// swallowed. The 100ms keydown latch is fixed by ADR-05; the inter-command
/// humanised gap belongs to [queue].
class ExecuteVoiceCommand {
  ExecuteVoiceCommand({
    required this.parser,
    required this.keybinds,
    required this.focusGuard,
    required this.queue,
    required this.injector,
    required this.executableName,
    required this.confidenceThreshold,
    this.log,
    this.latch = const Duration(milliseconds: 100),
    this.allowedActions,
  });

  /// Semantic action ids the user has enabled as voice commands. `null` = no
  /// filter (tests); a set (even empty) means a resolved action outside it is
  /// rejected with [CommandOutcome.commandDisabled].
  final Set<String>? allowedActions;

  final IntentParser parser;
  final KeybindRepository keybinds;
  final FocusGuard focusGuard;
  final SerialActionQueue queue;
  final InputInjector injector;
  final String executableName;
  final double confidenceThreshold;
  final ConsoleLog? log;
  final Duration latch;

  /// [isDuplicate] is consulted once the action is known — return `true` to
  /// suppress injection because the same command just fired (streaming
  /// early-fire → endpoint). Null = never a duplicate.
  Future<CommandResult> call(
    String transcript, {
    bool Function(String action)? isDuplicate,
  }) async {
    log?.transcript(transcript);

    final intent = await parser.parse(transcript);
    if (!intent.isActionable) {
      log?.warning('No intent recognised');
      return const CommandResult(
        CommandOutcome.parseFailed,
        'No intent recognised',
      );
    }
    log?.intent(
      '${intent.action}  conf=${intent.confidence.toStringAsFixed(2)}'
      '${intent.target != null ? '  target=${intent.target}' : ''}',
    );

    if (intent.confidence < confidenceThreshold) {
      log?.warning(
        'Rejected: confidence ${intent.confidence.toStringAsFixed(2)} '
        '< threshold ${confidenceThreshold.toStringAsFixed(2)}',
      );
      return CommandResult(
        CommandOutcome.lowConfidence,
        'Confidence below threshold',
        intent: intent,
      );
    }

    final spec = kIntentByAction[intent.action];
    if (spec == null) {
      return CommandResult(
        CommandOutcome.unknownIntent,
        'Intent "${intent.action}" not in catalogue',
        intent: intent,
      );
    }

    if (isDuplicate?.call(intent.action) ?? false) {
      log?.info('Duplicate — "${spec.label}" just fired, ignored');
      return CommandResult(
        CommandOutcome.duplicate,
        '${spec.label} — repeated',
        intent: intent,
      );
    }

    final allowed = allowedActions;
    if (allowed != null && !allowed.contains(intent.action)) {
      log?.warning('Command "${intent.action}" is disabled — ignored');
      return CommandResult(
        CommandOutcome.commandDisabled,
        '${spec.label} is disabled',
        intent: intent,
      );
    }

    final keybind = keybinds.byAction(spec.bindingId);
    if (keybind == null || !keybind.isBound) {
      log?.warning('Action ${spec.bindingId} is not bound in this profile');
      return CommandResult(
        CommandOutcome.unboundAction,
        '${spec.bindingId} unbound',
        intent: intent,
        keybind: keybind,
      );
    }
    log?.keybind('${spec.bindingId} -> ${keybind.rawInput}  '
        '[${keybind.scancodes.map((c) => c.toRadixString(16)).join(' ')}]'
        '${keybind.holdMs != null ? '  hold ${keybind.holdMs}ms' : ''}');

    if (!keybind.isInjectable) {
      return CommandResult(
        CommandOutcome.notInjectable,
        '${keybind.rawInput} cannot be injected (device/scancode gap)',
        intent: intent,
        keybind: keybind,
      );
    }

    if (!await focusGuard.isForeground(executableName)) {
      log?.warning('$executableName is not the foreground window — blocked');
      return CommandResult(
        CommandOutcome.gameNotFocused,
        '$executableName not focused',
        intent: intent,
        keybind: keybind,
      );
    }

    final effectiveLatch = keybind.holdMs != null
        ? Duration(milliseconds: keybind.holdMs!)
        : latch;
    await queue.enqueue(
      spec.label,
      () => injector.tapChord(keybind.scancodes, latch: effectiveLatch),
    );
    log?.success('Executed: ${spec.label}');
    return CommandResult(
      CommandOutcome.executed,
      spec.label,
      spokenReply: spec.reply,
      intent: intent,
      keybind: keybind,
    );
  }
}
