import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/text/natural_join.dart';
import '../../../core/trace/command_trace.dart';
import '../../../game/domain/entities/keybind.dart';
import '../../../game/domain/lore/game_version.dart';
import '../../../game/domain/lore/lore_reply.dart' show LoreTable;
import '../../../game/domain/utterance_outcome.dart';
import '../../../game/presentation/widgets/key_labels.dart';
import '../../../game/presentation/widgets/keybind_chip.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart' show commandRunnerProvider;
import '../../providers/chat_providers.dart';
import '../../providers/game_data_providers.dart';
import '../../providers/corpus_update_providers.dart' show corpusUpdateProvider;
import '../../providers/lore_providers.dart'
    show loreEnabledProvider, loreTurnLogEnabledProvider, ratedTurnsProvider;
import '../../providers/profile_providers.dart' show profileHistoryProvider;
import '../../theme/ava_theme.dart';
import '../../widgets/key_cap.dart';
import 'ask_field.dart' show pendingPromptText;
import 'details_dialog.dart';
import 'reply_control.dart';


/// Widest a balloon grows, as a share of the chat's width.
const _kMaxWidthFactor = 0.8;
const _kAvatarSize = 26.0;
const _kRadius = 14.0;
const _kTailRadius = 4.0;

/// One chat balloon: the pilot's on the right, A.V.A's on the left.
///
/// No [Tooltip] anywhere in a balloon: on Windows, tooltips inside a
/// scrolling list make the engine's accessibility bridge reject semantics
/// updates ("Failed to update ui::AXTree … will not be in the tree",
/// flutter/flutter#182444), hundreds per session, and a rejected update
/// freezes the tree for screen readers. Hover detail is drawn in the balloon
/// instead (see [_Timeline]).
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) => switch (message) {
        PilotMessage m => PilotBubble(message: m),
        AvaAnswer m => AnswerBubble(message: m),
        CommandFeedback m => CommandFeedbackBubble(message: m),
        LearnedFact m => LearnedFactBubble(message: m),
        ProfileAnswer m => _ProfileAnswerBubble(message: m),
        AvaNote m => NoteBubble(message: m),
      };
}

/// Marks balloons drawn on the Assistant's timeline ([ChatView] with
/// `timeline`): the time and A.V.A's mark move to the timeline's gutter, so
/// the balloons drop their own (A.V.A's get the "AVA" name above instead).
class InChatTimeline extends InheritedWidget {
  const InChatTimeline({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<InChatTimeline>() != null;

  @override
  bool updateShouldNotify(InChatTimeline oldWidget) => false;
}

String _clock(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

const _captionStyle = TextStyle(fontSize: 10.5, letterSpacing: 0.3);

Widget _separator() =>
    Text('  ·  ', style: _captionStyle.copyWith(color: AvaTheme.textDim));

class PilotBubble extends StatelessWidget {
  const PilotBubble({super.key, required this.message});

  final PilotMessage message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final spoken = message.via == ChatInput.voice;
    final timeline = InChatTimeline.of(context);
    return LayoutBuilder(
      builder: (context, box) => Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: box.maxWidth * _kMaxWidthFactor),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                      AvaTheme.accent.withValues(alpha: 0.16), AvaTheme.surface),
                  border: Border.all(color: AvaTheme.accent.withValues(alpha: 0.35)),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(_kRadius),
                    topRight: Radius.circular(_kRadius),
                    bottomLeft: Radius.circular(_kRadius),
                    bottomRight: Radius.circular(_kTailRadius),
                  ),
                ),
                child: SelectableText(message.text,
                    style: const TextStyle(fontSize: 13, height: 1.35)),
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    spoken ? Icons.mic_none_rounded : Icons.keyboard_outlined,
                    size: 12,
                    color: AvaTheme.textDim,
                    semanticLabel:
                        spoken ? l10n.chatVoiceInput : l10n.chatTypedInput,
                  ),
                  if (!timeline) ...[
                    const SizedBox(width: 4),
                    Text(_clock(message.at),
                        style: _captionStyle.copyWith(color: AvaTheme.textDim)),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A.V.A's side of the chat: the avatar, a balloon with its tail corner at
/// the bottom left, and a caption (time, and DETAILS when there's a trace).
class _AvaFrame extends StatelessWidget {
  const _AvaFrame({
    required this.at,
    required this.child,
    this.accent,
    this.onDetails,
    this.action,
    this.message,
  });

  final DateTime at;
  final Widget child;

  /// The reply shown, to stop or replay its voice from the caption; null for
  /// a note, which is never said.
  final ChatMessage? message;

  /// A second caption link after the time (a learned fact's Undo): its
  /// label, and what tapping it does (null: shown dim, not tappable).
  final ({String label, VoidCallback? onTap})? action;

  /// Tints the balloon's border and background (a command's status).
  final Color? accent;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final tint = accent;
    final timeline = InChatTimeline.of(context);
    return LayoutBuilder(
      builder: (context, box) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!timeline) ...[
            const _Avatar(),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxWidth: box.maxWidth * _kMaxWidthFactor -
                      (timeline ? 0 : _kAvatarSize)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (timeline)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text('AVA',
                          style: TextStyle(
                              fontFamily: AvaTheme.logoFontFamily,
                              fontSize: 11,
                              letterSpacing: 3,
                              color: AvaTheme.accent)),
                    ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(_kRadius),
                        topRight: Radius.circular(_kRadius),
                        bottomLeft: Radius.circular(_kTailRadius),
                        bottomRight: Radius.circular(_kRadius),
                      ),
                      border: Border.all(
                        color: tint == null
                            ? Colors.white.withValues(alpha: 0.07)
                            : tint.withValues(alpha: 0.45),
                      ),
                      color: tint == null ? AvaTheme.surfaceHi : null,
                      gradient: tint == null
                          ? null
                          : LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                AvaTheme.surfaceHi,
                                Color.alphaBlend(
                                    tint.withValues(alpha: 0.06), AvaTheme.surface),
                              ],
                            ),
                      boxShadow: tint == null
                          ? null
                          : [
                              BoxShadow(
                                  color: tint.withValues(alpha: 0.10),
                                  blurRadius: 14),
                            ],
                    ),
                    child: child,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // On the timeline the time is in the gutter.
                      if (!timeline)
                        Text(_clock(at),
                            style: _captionStyle.copyWith(color: AvaTheme.textDim)),
                      if (message case final said?)
                        ReplyControl(
                          message: said,
                          leading: timeline ? null : _separator(),
                          trailing: timeline && (onDetails != null || action != null)
                              ? _separator()
                              : null,
                        ),
                      if (onDetails != null) ...[
                        if (!timeline) _separator(),
                        InkWell(
                          mouseCursor: AvaTheme.clickable,
                          onTap: onDetails,
                          child: Text(
                              l10n.logsDetails
                                  .toUpperCase(),
                              style: _captionStyle.copyWith(
                                  color: AvaTheme.accent, letterSpacing: 1)),
                        ),
                      ],
                      if (action case final a?) ...[
                        if (!timeline || onDetails != null) _separator(),
                        InkWell(
                          mouseCursor:
                              a.onTap == null ? MouseCursor.defer : AvaTheme.clickable,
                          onTap: a.onTap,
                          child: Text(a.label.toUpperCase(),
                              style: _captionStyle.copyWith(
                                  color: a.onTap == null
                                      ? AvaTheme.textDim
                                      : AvaTheme.accent,
                                  letterSpacing: 1)),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A.V.A's mark beside its balloons: the wordmark's "A" in a small ring.
class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _kAvatarSize,
      height: _kAvatarSize,
      // Lines the ring up with the balloon, above its caption.
      margin: const EdgeInsets.only(bottom: 18),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AvaTheme.accent.withValues(alpha: 0.10),
        border: Border.all(color: AvaTheme.accent.withValues(alpha: 0.6)),
      ),
      child: Text('A',
          style: TextStyle(
              fontFamily: AvaTheme.logoFontFamily,
              fontSize: 12,
              color: AvaTheme.accent)),
    );
  }
}

/// A lore (or help) reply, asks and offers included. DETAILS opens how it
/// was answered in the DETAILS modal ([showLoreDetails]).
class AnswerBubble extends ConsumerWidget {
  const AnswerBubble({super.key, required this.message});

  final AvaAnswer message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    // "Not right" only when the turn is being kept: it has nowhere else to go.
    final id = message.at.microsecondsSinceEpoch;
    final keeping = ref.watch(loreTurnLogEnabledProvider);
    final rated = ref.watch(ratedTurnsProvider).contains(id);
    return _AvaFrame(
      at: message.at,
      message: message,
      action: !keeping
          ? null
          : rated
              ? (label: l10n.chatNotRightNoted, onTap: null)
              : (
                  label: l10n.chatNotRight,
                  onTap: () => ref.read(ratedTurnsProvider.notifier).notRight(id),
                ),
      onDetails: () => showLoreDetails(context,
          question: message.question, reply: message.reply, at: message.at),
      child: switch (message.reply.table) {
        null => CappedReply(text: message.reply.answer),
        final table => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              CappedReply(text: message.reply.answer),
              const SizedBox(height: 10),
              LoreTableView(table: table),
            ],
          ),
      },
    );
  }
}

/// Lines of a reply shown before the rest goes behind SEE MORE.
const kReplyCapLines = 8;

/// A reply only folds when it runs this many lines past [kReplyCapLines]:
/// hiding one or two lines behind a link is worse than showing them.
const kReplyCapSlackLines = 2;

const _replyStyle = TextStyle(fontSize: 13, height: 1.4);

/// An answer's words, folded to [kReplyCapLines] lines under a fade with a
/// SEE MORE link (the DETAILS link's look) when it runs longer; SEE LESS
/// folds it again. A reply that fits is just the text. Only what is shown is
/// cut: the whole reply is still selectable once open and still spoken in
/// full by Play.
///
/// The length is measured with [TextPainter] at the width the balloon gives,
/// so the decision needs no frame of its own.
class CappedReply extends StatefulWidget {
  const CappedReply({super.key, required this.text});

  final String text;

  @override
  State<CappedReply> createState() => _CappedReplyState();
}

class _CappedReplyState extends State<CappedReply> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final text = SelectableText(widget.text, style: _replyStyle);
    return LayoutBuilder(builder: (context, box) {
      if (!box.hasBoundedWidth) return text;
      final painter = TextPainter(
        text: TextSpan(text: widget.text, style: _replyStyle),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout(maxWidth: box.maxWidth);
      final full = painter.height;
      painter.dispose();
      final line = scaler.scale(_replyStyle.fontSize!) * _replyStyle.height!;
      if (full <= line * (kReplyCapLines + kReplyCapSlackLines)) return text;

      final cap = line * kReplyCapLines;
      final folded = Stack(
        children: [
          SizedBox(
            height: cap,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minHeight: 0,
                maxHeight: full + line * 2,
                child: text,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: line * 2.5,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AvaTheme.surfaceHi.withValues(alpha: 0),
                      AvaTheme.surfaceHi,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: _open ? text : folded,
          ),
          const SizedBox(height: 6),
          InkWell(
            mouseCursor: AvaTheme.clickable,
            onTap: () => setState(() => _open = !_open),
            child: Text(
              (_open ? l10n.chatSeeLess : l10n.chatSeeMore).toUpperCase(),
              style: _captionStyle.copyWith(
                  color: AvaTheme.accent, letterSpacing: 1),
            ),
          ),
        ],
      );
    });
  }
}

/// A comparison's table ([LoreReply.table]): the things compared across
/// the top, a stat per row, the best value on a stat lit in the accent. A
/// missing value is a dash. The stat names take what they need and the
/// columns share the rest, a long value (a maker's full name) wrapping, so
/// the table always fits its balloon.
/// No [Tooltip]: it sits in a scrolling list (see the chat's note on the
/// Windows accessibility bridge).
class LoreTableView extends StatelessWidget {
  const LoreTableView({super.key, required this.table});

  final LoreTable table;

  @override
  Widget build(BuildContext context) {
    const cellPad = EdgeInsets.symmetric(horizontal: 10, vertical: 5);
    final dim = TextStyle(fontSize: 11.5, color: AvaTheme.textDim);
    return ConstrainedBox(
      // As wide as its columns need, never wider than the balloon.
      constraints: BoxConstraints(maxWidth: 160.0 * (table.columns.length + 1)),
      child: Table(
        columnWidths: const {0: IntrinsicColumnWidth()},
        defaultColumnWidth: const FlexColumnWidth(),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder(horizontalInside: BorderSide(color: AvaTheme.surfaceHi)),
        children: [
          TableRow(children: [
            const SizedBox.shrink(),
            for (final c in table.columns)
              Padding(
                padding: cellPad,
                child: Text(c,
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AvaTheme.accent)),
              ),
          ]),
          for (final r in table.rows)
            TableRow(children: [
              Padding(padding: cellPad.copyWith(left: 0), child: Text(r.label, style: dim)),
              for (final (i, v) in r.values.indexed)
                Padding(
                  padding: cellPad,
                  child: Text(v ?? '—',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        fontWeight: r.best == i ? FontWeight.w700 : FontWeight.w400,
                        color: v == null ? AvaTheme.textDim : (r.best == i ? AvaTheme.accent : AvaTheme.text),
                      )),
                ),
            ]),
        ],
      ),
    );
  }
}

/// What A.V.A noted about the pilot's own things, with Undo while the
/// change stands.
class LearnedFactBubble extends ConsumerWidget {
  const LearnedFactBubble({super.key, required this.message});

  final LearnedFact message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final id = message.changeId;
    final undone = id != null &&
        (ref.watch(profileHistoryProvider).value ?? const [])
            .any((c) => c.id == id && c.undone);
    return _AvaFrame(
      at: message.at,
      message: message,
      accent: id == null ? null : AvaTheme.ok,
      action: id == null
          ? null
          : undone
              ? (label: l10n.chatUndone, onTap: null)
              : (
                  label: l10n.chatUndo,
                  onTap: () => ref.read(commandRunnerProvider.notifier).undoChange(id),
                ),
      child: SelectableText(message.text, style: const TextStyle(fontSize: 13, height: 1.4)),
    );
  }
}

class _ProfileAnswerBubble extends StatelessWidget {
  const _ProfileAnswerBubble({required this.message});

  final ProfileAnswer message;

  @override
  Widget build(BuildContext context) => _AvaFrame(
        at: message.at,
        message: message,
        child: SelectableText(message.text, style: const TextStyle(fontSize: 13, height: 1.4)),
      );
}

/// Why a question can't be answered, or that it can be now.
String gameDataText(AppL10n l10n, GameDataAvailability state) => switch (state) {
      GameDataReady() => l10n.chatGameDataReady,
      LoreOff() => l10n.chatLoreOff,
      GameDataMissing(:final problem?) => l10n.chatGameDataFailed(problem),
      GameDataMissing() => l10n.chatGameDataMissing,
      GameDataChecking() => l10n.chatGameDataChecking,
      GameDataDownloading(:final received, :final total) =>
        l10n.chatGameDataDownloading(_megabytes(received), _megabytes(total)),
      GameDataNeedsNewerApp() => l10n.chatGameDataNeedsApp,
    };

String _megabytes(int bytes) => (bytes / 1e6).toStringAsFixed(0);

/// "Game data updated to 4.11: 7 new ships and 16 new blueprints."
String gameDataNews(AppL10n l10n, GameDataUpdatedNote note) {
  final added = [
    if (note.ships > 0) l10n.chatNewShips(note.ships),
    if (note.items > 0) l10n.chatNewItems(note.items),
    if (note.blueprints > 0) l10n.chatNewBlueprints(note.blueprints),
  ];
  final version = shortGameVersion(note.gameVersion);
  return added.isEmpty
      ? l10n.chatGameDataUpdated(version)
      : l10n.chatGameDataUpdatedWith(version, naturalJoin(added));
}

/// A.V.A explaining why nothing happened, with a button where she can fix it.
class NoteBubble extends ConsumerWidget {
  const NoteBubble({super.key, required this.message});

  final AvaNote message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final gameData = _gameData(ref);
    final text = switch (message) {
      // Lore on since: what still stands in the way, or nothing.
      NeedsCallWordNote() =>
        gameData == null || gameData is LoreOff ? l10n.chatNeedsCallWord : gameDataText(l10n, gameData),
      LoreUnavailableNote(answered: true) when gameData is GameDataReady => l10n.chatGameDataIn,
      LoreUnavailableNote(:final cause) => gameDataText(l10n, gameData ?? cause),
      final GameDataUpdatedNote note => gameDataNews(l10n, note),
      StillWaitingNote(:final pending) =>
        l10n.chatStillWaiting(pendingPromptText(l10n, pending) ?? ''),
    };
    final words = Text(text.trim(),
        style: TextStyle(
            fontSize: 12.5,
            height: 1.4,
            fontStyle: FontStyle.italic,
            color: AvaTheme.textDim));
    return _AvaFrame(
      at: message.at,
      action: switch (gameData) {
        LoreOff() => (
            label: l10n.chatLoreTurnOn,
            onTap: () => ref.read(loreEnabledProvider.notifier).set(true),
          ),
        GameDataMissing(:final problem) => (
            label: problem == null ? l10n.chatGameDataGet : l10n.chatGameDataRetry,
            onTap: () => ref.read(corpusUpdateProvider.notifier).getGameData(),
          ),
        _ => null,
      },
      child: gameData is GameDataDownloading
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                words,
                const SizedBox(height: 8),
                LinearProgressIndicator(
                    value: gameData.total == 0 ? null : gameData.received / gameData.total),
              ],
            )
          : words,
    );
  }

  /// The present state, for the newest note about it only: an older one keeps
  /// the cause it was posted with, and no button.
  GameDataAvailability? _gameData(WidgetRef ref) {
    if (message is StillWaitingNote || message is GameDataUpdatedNote) return null;
    final newest = ref.watch(chatLogProvider.select((chat) => chat.lastWhere(
        (m) => m is LoreUnavailableNote || m is NeedsCallWordNote,
        orElse: () => message)));
    if (!identical(newest, message)) return null;
    return ref.watch(gameDataAvailabilityProvider);
  }
}

/// Pipeline stages shown on the timeline: abbreviation → trace step label.
const commandStages = <(String, String)>[
  ('S', 'Speech-to-text'),
  ('I', 'Intent Engine'),
  ('K', 'Keybind Resolver'),
  ('J', 'Win32 Injection'),
  ('R', 'Spoken reply'),
];

/// Worst status first: a chain repeats stage labels once per clause, and a
/// failure or skip anywhere should surface on that stage's dot.
const _severity = [
  TraceStepStatus.error,
  TraceStepStatus.skipped,
  TraceStepStatus.disabled,
  TraceStepStatus.ok,
];

/// The step of [trace] labelled [label] with the worst status, or null when
/// the trace never reached it.
TraceStep? worstTraceStep(CommandTrace trace, String label) {
  final steps = trace.steps.where((s) => s.label == label).toList();
  for (final status in _severity) {
    for (final s in steps) {
      if (s.status == status) return s;
    }
  }
  return null;
}

Color traceStatusColor(TraceStepStatus? s) => switch (s) {
      TraceStepStatus.ok => AvaTheme.ok,
      TraceStepStatus.skipped => AvaTheme.warn,
      TraceStepStatus.disabled => Colors.white38,
      TraceStepStatus.error => AvaTheme.danger,
      null => Colors.white24,
    };

/// One command attempt: its status (green when injected, yellow when
/// withheld, red when it didn't run, grey when nothing could take it), what
/// ran, the key(s) it pressed, a compact S·I·K·J·R stage timeline and
/// DETAILS opening the full trace.
class CommandFeedbackBubble extends StatelessWidget {
  const CommandFeedbackBubble({super.key, required this.message});

  final CommandFeedback message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final m = message;
    final (Color color, IconData icon, String status) = switch (m.status) {
      CommandFeedbackStatus.executed =>
        (AvaTheme.ok, Icons.check_rounded, l10n.commandStatusExecuted),
      CommandFeedbackStatus.notInjected => (
          AvaTheme.warn,
          Icons.priority_high_rounded,
          l10n.commandStatusNotInjected,
        ),
      CommandFeedbackStatus.failed =>
        (AvaTheme.danger, Icons.close_rounded, l10n.commandStatusFailed),
      CommandFeedbackStatus.ignored =>
        (AvaTheme.textDim, Icons.block_rounded, l10n.commandStatusIgnored),
    };
    final ran = m.status == CommandFeedbackStatus.executed ||
        m.status == CommandFeedbackStatus.notInjected;
    final label = switch (m.ignored) {
      IgnoreReason.noCommandsEnabled => l10n.chatIgnoredNoCommands,
      _ => m.label,
    };

    return _AvaFrame(
      at: m.at,
      message: m,
      accent: color,
      onDetails: () => showCommandDetails(context,
          label: label,
          trace: m.trace,
          status: (color: color, text: status),
          keys: m.keys,
          notPressed: m.notPressed),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _StatusPill(color: color, icon: icon, label: status),
          const SizedBox(height: 8),
          Text(label,
              style: TextStyle(
                fontSize: ran ? 14 : 13,
                height: 1.35,
                fontWeight: ran ? FontWeight.w600 : FontWeight.w400,
              )),
          if (m.keys.any((k) => k.isBound)) ...[
            const SizedBox(height: 12),
            CommandKeys(keys: m.keys, color: color),
          ],
          if (m.notPressed.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l10n.commandNotPressed.toUpperCase(),
                    style: TextStyle(
                        color: AvaTheme.textDim, fontSize: 10, letterSpacing: 1)),
                for (final key in m.notPressed) KeybindChip(bind: key, muted: true),
              ],
            ),
          ],
          const SizedBox(height: 12),
          _Timeline(trace: m.trace),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(
      {required this.color, required this.icon, required this.label});

  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.14),
            border: Border.all(color: color, width: 1.5),
          ),
          child: Icon(icon, color: color, size: 12),
        ),
        const SizedBox(width: 6),
        Text(label.toUpperCase(),
            style: TextStyle(
                color: color,
                fontSize: 10.5,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700)),
      ],
    );
  }
}

/// The chords a command pressed (or would have), as keycaps: a single chord is
/// shown large; several (a macro or a chain) shrink and wrap, capped at
/// [_maxChords] with a "+N" for the rest.
class CommandKeys extends StatelessWidget {
  const CommandKeys({super.key, required this.keys, required this.color});

  final List<Keybind> keys;
  final Color color;

  static const _maxChords = 4;

  @override
  Widget build(BuildContext context) {
    final bound = keys.where((k) => k.isBound).toList();
    final shown = bound.take(_maxChords).toList();
    final big = shown.length == 1;

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        for (final k in shown) _Chord(bind: k, big: big, color: color),
        if (bound.length > shown.length)
          Text('+${bound.length - shown.length}',
              style: TextStyle(color: AvaTheme.textDim, fontSize: 13)),
      ],
    );
  }
}

/// One chord ("Left Alt + N") as a row of keycaps joined by "+", followed by a
/// "HOLD" tag for press-and-hold bindings.
class _Chord extends StatelessWidget {
  const _Chord({required this.bind, required this.big, required this.color});

  final Keybind bind;
  final bool big;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final labels = keyLabels(bind);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: big ? 6 : 4),
              child: Text('+',
                  style: TextStyle(
                      color: AvaTheme.textDim, fontSize: big ? 16 : 12)),
            ),
          KeyCap(label: labels[i], big: big, color: color),
        ],
        if (keybindIsHold(bind))
          Padding(
            padding: EdgeInsets.only(left: big ? 10 : 6),
            child: Text(AppL10n.of(context).keyHoldTag.toUpperCase(),
                style: TextStyle(
                    color: AvaTheme.textDim,
                    fontSize: big ? 11 : 10,
                    letterSpacing: 1.5)),
          ),
      ],
    );
  }
}

/// The S·I·K·J·R dots. Hovering one shows that stage and what it did beside
/// the dots, inside the balloon: to their right, so the dots never move (in
/// the bottom-anchored chat, a taller balloon would shift them under the
/// pointer).
class _Timeline extends StatefulWidget {
  const _Timeline({required this.trace});

  final CommandTrace trace;

  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  int? _hovered;

  TraceStep? _worst(String label) => worstTraceStep(widget.trace, label);

  static String _describe(String label, TraceStep? step) {
    final detail = step?.detail ?? '';
    return detail.isEmpty ? label : '$label: $detail';
  }

  @override
  Widget build(BuildContext context) {
    final steps = [for (final (abbr, label) in commandStages) (abbr, label, _worst(label))];
    final hovered = _hovered;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0)
            Container(
                width: 12, height: 1.5, color: Colors.white.withValues(alpha: 0.14)),
          MouseRegion(
            onEnter: (_) => setState(() => _hovered = i),
            onExit: (_) => setState(() {
              if (_hovered == i) _hovered = null;
            }),
            child: Semantics(
              label: _describe(steps[i].$2, steps[i].$3),
              excludeSemantics: true,
              child: _StageDot(abbr: steps[i].$1, step: steps[i].$3),
            ),
          ),
        ],
        if (hovered != null) ...[
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              _describe(steps[hovered].$2, steps[hovered].$3),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AvaTheme.textDim, fontSize: 11),
            ),
          ),
        ],
      ],
    );
  }
}

class _StageDot extends StatelessWidget {
  const _StageDot({required this.abbr, required this.step});

  final String abbr;
  final TraceStep? step;

  @override
  Widget build(BuildContext context) {
    final color = traceStatusColor(step?.status);
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.16),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Text(abbr,
          style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800)),
    );
  }
}
