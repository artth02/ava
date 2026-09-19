import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/trace/command_trace.dart';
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
/// S·I·K·J·R stage timeline, and a Details button opening the full trace.
class LastCommandCard extends ConsumerWidget {
  const LastCommandCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cmd = ref.watch(lastExecutedCommandProvider);

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Padding(
          key: ValueKey(cmd?.at),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: _Card(cmd: cmd),
        ),
      ),
    );
  }
}

/// [cmd] null = nothing executed yet: a dim placeholder so the card is always
/// there to be found.
class _Card extends StatelessWidget {
  const _Card({required this.cmd});

  final ExecutedCommand? cmd;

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
          Expanded(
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
          if (c != null) ...[
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: () => showCommandTraceDialog(context, c.trace),
              style: OutlinedButton.styleFrom(
                foregroundColor: AvaTheme.accent,
                side: BorderSide(color: AvaTheme.accent.withValues(alpha: 0.5)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6)),
              ),
              child: Text(l10n.logsDetails.toUpperCase(),
                  style: const TextStyle(fontSize: 11, letterSpacing: 1)),
            ),
          ],
        ],
      ),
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
