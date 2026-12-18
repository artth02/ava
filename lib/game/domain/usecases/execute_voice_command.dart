import 'dart:math';

import '../../../core/logging/console_log.dart';
import '../../../core/platform/focus_guard.dart';
import '../../../core/platform/input_injector.dart';
import '../../../core/queue/serial_action_queue.dart';
import '../../../core/trace/command_trace.dart';
import '../entities/keybind.dart';
import '../../../domain/entities/voice_intent.dart';
import '../command_reply.dart';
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
    this.wouldPress = const [],
    this.chords = const [],
  });

  final CommandOutcome outcome;

  /// Console-facing summary (English label / failure reason).
  final String message;

  /// Confirmation to speak after a successful injection, in the request's
  /// language. Null unless [didExecute].
  final String? spokenReply;

  final VoiceIntent? intent;
  final Keybind? keybind;

  /// The chords the command would press, in order — for display only. Set
  /// only when the command was recognised but deliberately not run
  /// (low confidence, duplicate, disabled); empty otherwise.
  final List<Keybind> wouldPress;

  /// The chords this command sent, in press order — or would have sent had the
  /// game been focused ([CommandOutcome.gameNotFocused]). Empty otherwise.
  final List<Keybind> chords;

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
    this.minMacroGap = const Duration(milliseconds: 350),
    this.maxMacroGap = const Duration(milliseconds: 700),
    ReplyPicker? replies,
  }) : replies = replies ?? ReplyPicker();

  /// Chooses the spoken confirmation. Shared across rebuilds by its provider,
  /// so "never the line said last" holds when the keymap reloads.
  final ReplyPicker replies;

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

  /// Pause between successive keychords of a multi-[IntentSpec.bindingIds]
  /// macro — distinct from [queue]'s own inter-keychord gap, which paces raw
  /// scancode timing rather than whole commands. Randomized per pair so a
  /// macro doesn't fire its steps back-to-back.
  final Duration minMacroGap;
  final Duration maxMacroGap;
  static final Random _rng = Random();

  /// [isDuplicate] is consulted once the action is known — return `true` to
  /// suppress injection because the same command just fired (streaming
  /// early-fire → endpoint). Null = never a duplicate.
  Future<CommandResult> call(
    String transcript, {
    bool Function(String action)? isDuplicate,
    TraceRecorder? trace,
  }) async {
    // Callers that don't care about tracing (most tests) needn't pass one.
    trace ??= TraceRecorder();
    log?.transcript(transcript);

    final intent = await trace.step(
      'Intent Engine',
      () => parser.parse(transcript),
      detail: (i) => i.isActionable
          ? '${i.action}  conf=${i.confidence.toStringAsFixed(2)}'
          : 'no intent recognised',
    );
    if (!intent.isActionable) {
      log?.warning('No intent recognised');
      trace.skip('Keybind Resolver', 'no intent recognised');
      trace.skip('Win32 Injection', 'no intent recognised');
      trace.skip('Spoken reply', 'no intent recognised');
      return const CommandResult(
        CommandOutcome.parseFailed,
        'No intent recognised',
      );
    }
    log?.intent(
      '${intent.action}  conf=${intent.confidence.toStringAsFixed(2)}'
      '${intent.target != null ? '  target=${intent.target}' : ''}',
    );

    final resolverSw = Stopwatch()..start();
    final spec = kIntentByAction[intent.action];

    if (intent.confidence < confidenceThreshold) {
      log?.warning(
        'Rejected: confidence ${intent.confidence.toStringAsFixed(2)} '
        '< threshold ${confidenceThreshold.toStringAsFixed(2)}',
      );
      trace.add('Keybind Resolver', TraceStepStatus.error,
          detail: 'confidence ${intent.confidence.toStringAsFixed(2)} '
              '< threshold ${confidenceThreshold.toStringAsFixed(2)}',
          durationMs: resolverSw.elapsedMilliseconds);
      trace.skip('Win32 Injection', 'resolver failed');
      trace.skip('Spoken reply', 'command did not execute');
      return CommandResult(
        CommandOutcome.lowConfidence,
        'Confidence below threshold',
        intent: intent,
        wouldPress: _wouldPress(spec),
      );
    }

    if (spec == null) {
      trace.add('Keybind Resolver', TraceStepStatus.error,
          detail: 'intent "${intent.action}" not in catalogue',
          durationMs: resolverSw.elapsedMilliseconds);
      trace.skip('Win32 Injection', 'resolver failed');
      trace.skip('Spoken reply', 'command did not execute');
      return CommandResult(
        CommandOutcome.unknownIntent,
        'Intent "${intent.action}" not in catalogue',
        intent: intent,
      );
    }

    if (isDuplicate?.call(intent.action) ?? false) {
      log?.info('Duplicate — "${spec.label}" just fired, ignored');
      trace.add('Keybind Resolver', TraceStepStatus.error,
          detail: '${spec.label} — repeated, ignored',
          durationMs: resolverSw.elapsedMilliseconds);
      trace.skip('Win32 Injection', 'resolver failed');
      trace.skip('Spoken reply', 'command did not execute');
      return CommandResult(
        CommandOutcome.duplicate,
        '${spec.label} — repeated',
        intent: intent,
        wouldPress: _wouldPress(spec),
      );
    }

    final allowed = allowedActions;
    if (allowed != null && !allowed.contains(intent.action)) {
      log?.warning('Command "${intent.action}" is disabled — ignored');
      trace.add('Keybind Resolver', TraceStepStatus.disabled,
          detail: '${spec.label} is disabled',
          durationMs: resolverSw.elapsedMilliseconds);
      trace.skip('Win32 Injection', 'resolver disabled');
      trace.skip('Spoken reply', 'command did not execute');
      return CommandResult(
        CommandOutcome.commandDisabled,
        '${spec.label} is disabled',
        intent: intent,
        wouldPress: _wouldPress(spec),
      );
    }

    // Resolve + validate every bindingId before injecting any of them — a
    // multi-step macro is one semantic action, so a bad step should block
    // the whole thing rather than fire only part of it.
    final resolved = <Keybind>[];
    for (final bindingId in spec.bindingIds) {
      final keybind = keybinds.byAction(bindingId);
      if (keybind == null || !keybind.isBound) {
        log?.warning('Action $bindingId is not bound in this profile');
        trace.add('Keybind Resolver', TraceStepStatus.error,
            detail: '$bindingId unbound',
            durationMs: resolverSw.elapsedMilliseconds);
        trace.skip('Win32 Injection', 'resolver failed');
        trace.skip('Spoken reply', 'command did not execute');
        return CommandResult(
          CommandOutcome.unboundAction,
          '$bindingId unbound',
          intent: intent,
          keybind: keybind,
        );
      }
      if (!keybind.isInjectable) {
        trace.add('Keybind Resolver', TraceStepStatus.error,
            detail: '${keybind.rawInput} cannot be injected (device/scancode gap)',
            durationMs: resolverSw.elapsedMilliseconds);
        trace.skip('Win32 Injection', 'resolver failed');
        trace.skip('Spoken reply', 'command did not execute');
        return CommandResult(
          CommandOutcome.notInjectable,
          '${keybind.rawInput} cannot be injected (device/scancode gap)',
          intent: intent,
          keybind: keybind,
        );
      }
      log?.keybind(
          '$bindingId -> ${keybind.rawInput}  '
          '[${keybind.scancodes.map((c) => c.toRadixString(16)).join(' ')}]'
          '${keybind.holdMs != null ? '  hold ${keybind.holdMs}ms' : ''}',
          data: keybind);
      resolved.add(keybind);
    }

    if (!await focusGuard.isForeground(executableName)) {
      log?.warning('$executableName is not the foreground window — blocked');
      // The resolver itself succeeded (every keybind was valid and
      // injectable) — it's the injection that's withheld because the game
      // isn't focused, not a resolution failure.
      trace.add('Keybind Resolver', TraceStepStatus.ok,
          detail: '${spec.label} -> ${resolved.map((k) => k.rawInput).join(', ')}',
          durationMs: resolverSw.elapsedMilliseconds);
      trace.skip('Win32 Injection', '$executableName not focused');
      trace.skip('Spoken reply', 'command did not execute');
      return CommandResult(
        CommandOutcome.gameNotFocused,
        '$executableName not focused',
        intent: intent,
        keybind: resolved.last,
        chords: resolved,
      );
    }

    trace.add('Keybind Resolver', TraceStepStatus.ok,
        detail: '${spec.label} -> ${resolved.map((k) => k.rawInput).join(', ')}',
        durationMs: resolverSw.elapsedMilliseconds);

    await trace.step(
      'Win32 Injection',
      () async {
        for (var i = 0; i < resolved.length; i++) {
          if (i > 0) await Future.delayed(_nextMacroGap());
          final keybind = resolved[i];
          final effectiveLatch = keybind.holdMs != null
              ? Duration(milliseconds: keybind.holdMs!)
              : latch;
          await queue.enqueue(
            spec.label,
            () => injector.tapChord(keybind.scancodes, latch: effectiveLatch),
          );
        }
      },
      detail: (_) => '${resolved.length} chord(s)',
    );
    log?.success('Executed: ${spec.label}');
    return CommandResult(
      CommandOutcome.executed,
      spec.label,
      spokenReply: replies.pick(spec, transcript),
      intent: intent,
      keybind: resolved.last,
      chords: resolved,
    );
  }

  /// Bound chords of [spec] in press order, without validating injectability —
  /// only for showing what a rejected command would have pressed.
  List<Keybind> _wouldPress(IntentSpec? spec) => [
        for (final id in spec?.bindingIds ?? const <String>[])
          if (keybinds.byAction(id) case final Keybind k when k.isBound) k,
      ];

  Duration _nextMacroGap() {
    final spanMs = maxMacroGap.inMilliseconds - minMacroGap.inMilliseconds;
    if (spanMs <= 0) return minMacroGap;
    return minMacroGap + Duration(milliseconds: _rng.nextInt(spanMs + 1));
  }
}
