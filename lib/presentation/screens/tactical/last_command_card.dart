import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/trace/command_trace.dart';
import '../../../game/domain/entities/keybind.dart';
import '../../../game/presentation/widgets/key_labels.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../theme/ava_theme.dart';
import 'command_trace_dialog.dart';

/// Pipeline stages shown on the timeline: abbreviation → trace step label.
const _stages = <(String, String)>[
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

Color _statusColor(TraceStepStatus? s) => switch (s) {
      TraceStepStatus.ok => AvaTheme.ok,
      TraceStepStatus.skipped => AvaTheme.warn,
      TraceStepStatus.disabled => Colors.white38,
      TraceStepStatus.error => AvaTheme.danger,
      null => Colors.white24,
    };

/// Card under the header showing the last recognised command — green when
/// injected, yellow when withheld (game not running) — or an idle placeholder
/// before the first one. It has a status badge, the command, a compact
/// S·I·K·J·R stage timeline, a Details button opening the full trace, and a
/// Logs switch that shows or hides the log history + command field below.
class LastCommandCard extends ConsumerWidget {
  const LastCommandCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cmd = ref.watch(lastExecutedCommandProvider);
    final showLogs = ref.watch(logPanelVisibleProvider);

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Padding(
          key: ValueKey(cmd?.at),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: _Card(
            cmd: cmd,
            showLogs: showLogs,
            onShowLogsChanged: (v) =>
                ref.read(logPanelVisibleProvider.notifier).set(v),
          ),
        ),
      ),
    );
  }
}

/// [cmd] null = nothing executed yet: a dim placeholder so the card is always
/// there to be found.
class _Card extends StatelessWidget {
  const _Card({
    required this.cmd,
    required this.showLogs,
    required this.onShowLogsChanged,
  });

  final ExecutedCommand? cmd;
  final bool showLogs;
  final ValueChanged<bool> onShowLogsChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final c = cmd;
    final (Color color, IconData icon, String statusText) = c == null
        ? (AvaTheme.textDim, Icons.schedule_rounded, l10n.commandStatusIdle)
        : switch (c.status) {
            CommandRunStatus.succeeded => (
                AvaTheme.ok,
                Icons.check_rounded,
                l10n.commandStatusExecuted,
              ),
            CommandRunStatus.notInjected => (
                AvaTheme.warn,
                Icons.priority_high_rounded,
                l10n.commandStatusNotInjected,
              ),
          };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AvaTheme.surfaceHi,
            Color.alphaBlend(color.withValues(alpha: 0.06), AvaTheme.surface),
          ],
        ),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.12), blurRadius: 18),
        ],
      ),
      child: Row(
        children: [
          _StatusBadge(color: color, icon: icon, label: statusText),
          const SizedBox(width: 16),
          // Non-flex and width-capped (long labels ellipsize), so the Expanded
          // below is exactly the free gap between this group and the buttons.
          ConstrainedBox(
            key: const ValueKey('card-left'),
            constraints: const BoxConstraints(maxWidth: 280),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  c?.label ?? l10n.commandWaiting,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                    color: c == null ? AvaTheme.textDim : null,
                  ),
                ),
                const SizedBox(height: 10),
                _Timeline(trace: c?.trace),
              ],
            ),
          ),
          // The command's key(s), big, centred in that free gap.
          Expanded(
            child: c != null && c.keys.isNotEmpty
                // heightFactor: shrink-wrap the height (a bare Center would
                // grow the card to fill any bounded height).
                ? Align(
                    heightFactor: 1,
                    child: _KeyDisplay(keys: c.keys, color: color),
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 12),
          Column(
            key: const ValueKey('card-right'),
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (c != null) ...[
                OutlinedButton(
                  onPressed: () => showCommandTraceDialog(context, c.trace),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AvaTheme.accent,
                    side: BorderSide(
                        color: AvaTheme.accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6)),
                  ),
                  child: Text(l10n.logsDetails.toUpperCase(),
                      style: const TextStyle(fontSize: 11, letterSpacing: 1)),
                ),
                const SizedBox(height: 6),
              ],
              _LogsToggle(value: showLogs, onChanged: onShowLogsChanged),
            ],
          ),
        ],
      ),
    );
  }
}

/// The chords a command pressed (or would have), as keycaps: a single chord is
/// shown large; several (a macro or a chain) shrink and wrap, capped at
/// [_maxChords] with a "+N" for the rest. Scales down rather than overflow.
class _KeyDisplay extends StatelessWidget {
  const _KeyDisplay({required this.keys, required this.color});

  final List<Keybind> keys;
  final Color color;

  static const _maxChords = 4;

  @override
  Widget build(BuildContext context) {
    final bound = keys.where((k) => k.isBound).toList();
    if (bound.isEmpty) return const SizedBox.shrink();
    final shown = bound.take(_maxChords).toList();
    final big = shown.length == 1;

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 14,
        runSpacing: 10,
        children: [
          for (final k in shown) _Chord(bind: k, big: big, color: color),
          if (bound.length > shown.length)
            Text('+${bound.length - shown.length}',
                style: TextStyle(color: AvaTheme.textDim, fontSize: 14)),
        ],
      ),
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
              padding: EdgeInsets.symmetric(horizontal: big ? 8 : 5),
              child: Text('+',
                  style: TextStyle(
                      color: AvaTheme.textDim, fontSize: big ? 24 : 13)),
            ),
          _KeyCap(label: labels[i], big: big, color: color),
        ],
        if (keybindIsHold(bind))
          Padding(
            padding: EdgeInsets.only(left: big ? 12 : 6),
            child: Text(AppL10n.of(context).keyHoldTag.toUpperCase(),
                style: TextStyle(
                    color: AvaTheme.textDim,
                    fontSize: big ? 13 : 10,
                    letterSpacing: 1.5)),
          ),
      ],
    );
  }
}

class _KeyCap extends StatelessWidget {
  const _KeyCap({required this.label, required this.big, required this.color});

  final String label;
  final bool big;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minWidth: big ? 68 : 36),
      padding: EdgeInsets.symmetric(horizontal: big ? 22 : 10, vertical: big ? 10 : 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(big ? 12 : 8),
        border: Border.all(color: color.withValues(alpha: 0.55)),
        // A solid offset shadow reads as the keycap's thickness.
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.35), offset: const Offset(0, 3)),
        ],
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: big ? 34 : 15,
          fontWeight: FontWeight.w700,
          height: 1.1,
        ),
      ),
    );
  }
}

/// "Logs" caption + switch: shows or hides the log history and command field.
class _LogsToggle extends StatelessWidget {
  const _LogsToggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.logPanelToggle.toUpperCase(),
            style: TextStyle(
                color: AvaTheme.textDim, fontSize: 10, letterSpacing: 1.5)),
        const SizedBox(width: 6),
        Switch(
          value: value,
          onChanged: onChanged,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(
      {required this.color, required this.icon, required this.label});

  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.4, end: 1),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutBack,
          builder: (context, t, child) => Transform.scale(scale: t, child: child),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.14),
              border: Border.all(color: color, width: 2),
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 12),
              ],
            ),
            child: Icon(icon, color: color, size: 26),
          ),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: TextStyle(
                color: AvaTheme.textDim, fontSize: 11, letterSpacing: 0.3)),
      ],
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.trace});

  final CommandTrace? trace;

  TraceStep? _worst(String label) {
    final steps = (trace?.steps ?? const <TraceStep>[]).where((s) => s.label == label).toList();
    for (final status in _severity) {
      for (final s in steps) {
        if (s.status == status) return s;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < _stages.length; i++) {
      final (abbr, label) = _stages[i];
      if (i > 0) {
        children.add(Container(
            width: 14, height: 1.5, color: Colors.white.withValues(alpha: 0.14)));
      }
      children.add(_StageDot(abbr: abbr, label: label, step: _worst(label)));
    }
    return Row(mainAxisSize: MainAxisSize.min, children: children);
  }
}

class _StageDot extends StatelessWidget {
  const _StageDot({required this.abbr, required this.label, required this.step});

  final String abbr;
  final String label;
  final TraceStep? step;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(step?.status);
    final detail = step?.detail ?? '';
    return Tooltip(
      message: detail.isEmpty ? label : '$label\n$detail',
      child: Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.16),
          border: Border.all(color: color, width: 1.5),
        ),
        child: Text(abbr,
            style: TextStyle(
                color: color, fontSize: 10.5, fontWeight: FontWeight.w800)),
      ),
    );
  }
}
