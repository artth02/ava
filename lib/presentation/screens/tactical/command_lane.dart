import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/trace/command_trace.dart';
import '../../../game/domain/utterance_outcome.dart';
import '../../../game/presentation/widgets/keybind_chip.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/chat_providers.dart';
import '../../theme/ava_theme.dart';
import 'chat_bubbles.dart';

/// The Assistant's command lane, beside the conversation: every command
/// attempt as a status-strip card ([CommandStripCard]), newest at the
/// bottom, in its own scrolling list. A thin timeline runs down its left
/// edge with a dot per card in the card's status colour.
class CommandLane extends ConsumerWidget {
  const CommandLane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final commands =
        ref.watch(chatLogProvider).whereType<CommandFeedback>().toList();
    return Stack(
      children: [
        // The timeline, fading out toward the top.
        Positioned(
          left: _kSpineX,
          top: 26,
          bottom: 0,
          width: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  AvaTheme.textDim.withValues(alpha: 0.4),
                  AvaTheme.textDim.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: _kCardInset, bottom: 10),
              child: Text(l10n.commandLaneTitle.toUpperCase(),
                  style: TextStyle(
                      color: AvaTheme.textDim, fontSize: 10, letterSpacing: 2)),
            ),
            Expanded(
              child: commands.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.only(left: _kCardInset),
                      child: Text(l10n.commandLaneEmpty,
                          style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
                    )
                  // Reversed: newest at the bottom stays in view as cards arrive.
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.only(top: 40, bottom: 8),
                      itemCount: commands.length,
                      itemBuilder: (_, i) {
                        final m = commands[commands.length - 1 - i];
                        return Padding(
                          key: ObjectKey(m),
                          padding: const EdgeInsets.only(top: 12),
                          child: _LaneEntry(message: m, latest: i == 0),
                        );
                      },
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

const double _kSpineX = 4;
const double _kCardInset = 18;
const double _kDot = 9;

/// A card with its dot on the lane's timeline.
class _LaneEntry extends StatelessWidget {
  const _LaneEntry({required this.message, required this.latest});

  final CommandFeedback message;
  final bool latest;

  @override
  Widget build(BuildContext context) {
    final color = commandStatusColor(message.status);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: _kSpineX + 0.5 - _kDot / 2,
          top: 17,
          child: Container(
            width: _kDot,
            height: _kDot,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: latest
                  ? [BoxShadow(color: color.withValues(alpha: 0.2), spreadRadius: 3)]
                  : null,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: _kCardInset),
          child: CommandStripCard(message: message),
        ),
      ],
    );
  }
}

/// A command attempt's status colour: green when injected, yellow when
/// withheld, red when it didn't run, grey when nothing could take it.
Color commandStatusColor(CommandFeedbackStatus s) => switch (s) {
      CommandFeedbackStatus.executed => AvaTheme.ok,
      CommandFeedbackStatus.notInjected => AvaTheme.warn,
      CommandFeedbackStatus.failed => AvaTheme.danger,
      CommandFeedbackStatus.ignored => AvaTheme.textDim,
    };

/// One command attempt, compact: a status-coloured edge, the key(s), what
/// ran and its status with the reason, the time, the pipeline as a track of
/// segments (hover one: a toast names the stage and what it did) and
/// DETAILS, which unfolds the whole trace in the card as a vertical flow.
class CommandStripCard extends StatefulWidget {
  const CommandStripCard({super.key, required this.message});

  final CommandFeedback message;

  @override
  State<CommandStripCard> createState() => _CommandStripCardState();
}

class _CommandStripCardState extends State<CommandStripCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final m = widget.message;
    final color = commandStatusColor(m.status);
    final status = switch (m.status) {
      CommandFeedbackStatus.executed => l10n.commandStatusExecuted,
      CommandFeedbackStatus.notInjected => l10n.commandStatusNotInjected,
      CommandFeedbackStatus.failed => l10n.commandStatusFailed,
      CommandFeedbackStatus.ignored => l10n.commandStatusIgnored,
    };
    // Why, when it didn't run: the injection step says (game not focused).
    final injection = worstTraceStep(m.trace, 'Win32 Injection');
    final reason = switch (m.status) {
      CommandFeedbackStatus.executed => '${m.trace.totalMs} ms',
      CommandFeedbackStatus.notInjected => injection?.detail ?? '',
      _ => '',
    };
    final label = switch (m.ignored) {
      IgnoreReason.noCommandsEnabled => l10n.chatIgnoredNoCommands,
      _ => m.label,
    };
    final ran = m.status == CommandFeedbackStatus.executed ||
        m.status == CommandFeedbackStatus.notInjected;
    final hasKeys = m.keys.any((k) => k.isBound);

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          color: AvaTheme.surfaceHi,
          border: Border(left: BorderSide(color: color, width: 3)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasKeys) ...[
                  Flexible(
                    flex: 0,
                    child: CommandKeys(keys: m.keys, color: color),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: TextStyle(
                            fontSize: ran ? 14 : 13,
                            height: 1.3,
                            fontWeight: ran ? FontWeight.w600 : FontWeight.w400,
                          )),
                      const SizedBox(height: 2),
                      Text(
                        reason.isEmpty ? status : '$status · $reason',
                        style: TextStyle(color: color, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(_clock(m.at),
                    style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
              ],
            ),
            if (m.notPressed.isNotEmpty) ...[
              const SizedBox(height: 8),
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
            const SizedBox(height: 6),
            Row(
              children: [
                StageTrack(trace: m.trace),
                const Spacer(),
                InkWell(
                  mouseCursor: AvaTheme.clickable,
                  onTap: () => setState(() => _open = !_open),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      (_open ? l10n.traceHide : l10n.logsDetails).toUpperCase(),
                      style: TextStyle(
                          color: AvaTheme.accent, fontSize: 10.5, letterSpacing: 1),
                    ),
                  ),
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: _open ? TraceFlow(trace: m.trace) : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

String _clock(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// The pipeline as one track: a segment per stage, in the stage's status
/// colour. Hovering a segment pops a toast above it with the stage's name
/// and what it did (an overlay, not a [Tooltip]: see [ChatBubble]).
class StageTrack extends StatelessWidget {
  const StageTrack({super.key, required this.trace});

  final CommandTrace trace;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (_, label) in commandStages)
          _StageSegment(label: label, step: worstTraceStep(trace, label)),
      ],
    );
  }
}

class _StageSegment extends StatefulWidget {
  const _StageSegment({required this.label, required this.step});

  final String label;
  final TraceStep? step;

  @override
  State<_StageSegment> createState() => _StageSegmentState();
}

class _StageSegmentState extends State<_StageSegment> {
  final _toast = OverlayPortalController();
  final _link = LayerLink();

  String get _what {
    final s = widget.step;
    if (s == null) return '—';
    if (s.detail.isNotEmpty) return s.detail;
    return s.durationMs != null ? '${s.durationMs} ms' : '—';
  }

  @override
  Widget build(BuildContext context) {
    final color = traceStatusColor(widget.step?.status);
    final hovered = _toast.isShowing;
    return Semantics(
      label: '${widget.label}: $_what',
      excludeSemantics: true,
      child: MouseRegion(
        onEnter: (_) => setState(_toast.show),
        onExit: (_) => setState(_toast.hide),
        child: CompositedTransformTarget(
          link: _link,
          child: OverlayPortal(
            controller: _toast,
            overlayChildBuilder: (_) => Positioned(
              left: 0,
              top: 0,
              child: CompositedTransformFollower(
                link: _link,
                showWhenUnlinked: false,
                targetAnchor: Alignment.topCenter,
                followerAnchor: Alignment.bottomCenter,
                offset: const Offset(0, -4),
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: _StageToast(label: widget.label, what: _what, color: color),
                  ),
                ),
              ),
            ),
            child: Padding(
              // A taller hit area than the bar itself.
              padding: const EdgeInsets.fromLTRB(0, 6, 3, 6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 22,
                height: hovered ? 6 : 4,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StageToast extends StatelessWidget {
  const _StageToast({required this.label, required this.what, required this.color});

  final String label;
  final String what;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 280),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: AvaTheme.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.4)),
            boxShadow: const [
              BoxShadow(color: Colors.black54, blurRadius: 22, offset: Offset(0, 8)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label,
                  style: TextStyle(
                      color: AvaTheme.text, fontSize: 11.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(what, style: TextStyle(color: color, fontSize: 11)),
            ],
          ),
        ),
        // The arrow, pointing down at the segment.
        CustomPaint(size: const Size(12, 6), painter: _ArrowPainter(color)),
      ],
    );
  }
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.border);

  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0);
    canvas.drawPath(path, Paint()..color = AvaTheme.bg);
    canvas.drawPath(
        path,
        Paint()
          ..color = border.withValues(alpha: 0.4)
          ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter old) => old.border != border;
}

/// The whole trace as a vertical flow: Mic → VAD → Speech-to-text → Intent
/// Engine → Keybind Resolver → Win32 Injection, with Spoken reply branching
/// off Intent Engine; each step its status dot, detail, time and a bar for
/// its share of the total, then the total.
class TraceFlow extends StatelessWidget {
  const TraceFlow({super.key, required this.trace});

  final CommandTrace trace;

  static const _chain = [
    'Mic',
    'VAD',
    'Speech-to-text',
    'Intent Engine',
    'Keybind Resolver',
    'Win32 Injection',
  ];
  static const _branch = 'Spoken reply';
  static const _branchFrom = 'Intent Engine';

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final byLabel = {for (final s in trace.steps) s.label: s};
    final rows = <Widget>[];
    for (final label in _chain) {
      rows.add(_FlowRow(label: label, step: byLabel[label], total: trace.totalMs));
      if (label == _branchFrom) {
        rows.add(_FlowRow(
            label: _branch, step: byLabel[_branch], total: trace.totalMs, branch: true));
      }
    }
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AvaTheme.textDim.withValues(alpha: 0.14))),
      ),
      child: Stack(
        children: [
          // The main line through the chain's dots.
          Positioned(
            left: _kFlowDotX - 0.5,
            top: 16,
            bottom: 44,
            width: 1,
            child: ColoredBox(color: AvaTheme.textDim.withValues(alpha: 0.3)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ...rows,
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.only(top: 8, bottom: 2),
                decoration: BoxDecoration(
                  border: Border(
                      top: BorderSide(color: AvaTheme.textDim.withValues(alpha: 0.12))),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: _kFlowGutter),
                    Expanded(
                      child: Text(l10n.traceTotal.toUpperCase(),
                          style: TextStyle(
                              color: AvaTheme.textDim, fontSize: 10.5, letterSpacing: 1)),
                    ),
                    Text('${trace.totalMs} ms',
                        style: TextStyle(
                            color: AvaTheme.text,
                            fontSize: 10.5,
                            fontFeatures: const [FontFeature.tabularFigures()])),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

const double _kFlowGutter = 34; // dot column + gap
const double _kFlowDotX = 12;
const double _kBranchIndent = 22;

class _FlowRow extends StatelessWidget {
  const _FlowRow({
    required this.label,
    required this.step,
    required this.total,
    this.branch = false,
  });

  final String label;
  final TraceStep? step;
  final int total;
  final bool branch;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final s = step;
    final color = traceStatusColor(s?.status);
    final ms = s?.status == TraceStepStatus.ok ? s?.durationMs : null;
    final trailing = switch (s?.status) {
      null => '—',
      TraceStepStatus.ok => ms != null ? '$ms ms' : '—',
      TraceStepStatus.skipped => l10n.traceStatusSkipped.toUpperCase(),
      TraceStepStatus.disabled => l10n.traceStatusDisabled.toUpperCase(),
      TraceStepStatus.error => 'FAILED',
    };
    final hollow = s == null || s.status == TraceStepStatus.disabled;
    final share = ms == null || total <= 0 ? 0.0 : (ms / total).clamp(0.04, 1.0);

    return Opacity(
      opacity: hollow ? 0.7 : 1,
      child: Padding(
        padding: EdgeInsets.only(left: branch ? _kBranchIndent : 0, top: 7, bottom: 7),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (branch)
              // A dashed elbow from the main line into the branch's dot.
              Positioned(
                left: _kFlowDotX - _kBranchIndent - 0.5,
                top: -12,
                child: CustomPaint(
                  size: const Size(_kBranchIndent, 18),
                  painter: _ElbowPainter(AvaTheme.textDim.withValues(alpha: 0.5)),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _kFlowGutter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3, left: _kFlowDotX - 5),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hollow ? AvaTheme.surfaceHi : color,
                          border: hollow ? Border.all(color: color, width: 1.5) : null,
                          boxShadow: s?.status == TraceStepStatus.skipped ||
                                  s?.status == TraceStepStatus.error
                              ? [BoxShadow(color: color.withValues(alpha: 0.2), spreadRadius: 3)]
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(label,
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      if (s != null && s.detail.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(s.detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
                      ],
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: Container(
                          height: 3,
                          color: AvaTheme.bg,
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: share,
                            child: ColoredBox(color: color),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(trailing,
                      style: TextStyle(
                        color: ms != null ? AvaTheme.ok : color,
                        fontSize: 10.5,
                        letterSpacing: ms != null ? 0 : 1,
                        fontWeight: ms != null ? FontWeight.w500 : FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      )),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ElbowPainter extends CustomPainter {
  _ElbowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    // Down from the main line, then across to the branch's dot.
    const dash = 3.0;
    for (var y = 0.0; y < size.height; y += dash * 2) {
      canvas.drawLine(Offset(0.5, y), Offset(0.5, (y + dash).clamp(0, size.height)), paint);
    }
    for (var x = 0.0; x < size.width; x += dash * 2) {
      canvas.drawLine(Offset(x, size.height), Offset((x + dash).clamp(0, size.width), size.height),
          paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ElbowPainter old) => old.color != color;
}
