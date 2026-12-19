import 'package:flutter/material.dart';

import '../../../core/trace/command_trace.dart';
import '../../../game/domain/entities/keybind.dart';
import '../../../game/domain/lore/lore_reply.dart';
import '../../../game/presentation/widgets/keybind_chip.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/smooth_scroll.dart';
import 'chat_bubbles.dart' show worstTraceStep;
import 'command_lane.dart';
import 'lore_details.dart';

/// A command attempt's DETAILS, from the chat, the command lane or the Logs:
/// what ran, its status, its key(s), and how it ran as a flow ([TraceFlow]).
Future<void> showCommandDetails(
  BuildContext context, {
  required String label,
  required CommandTrace trace,
  ({Color color, String text})? status,
  List<Keybind> keys = const [],
  List<Keybind> notPressed = const [],
}) {
  final l10n = AppL10n.of(context);
  final s = status ?? commandStatusFromTrace(l10n, trace);
  return showDialog<void>(
    context: context,
    builder: (_) => DetailsDialog(
      kind: l10n.detailsKindCommand,
      at: trace.startedAt,
      title: label,
      badges: [
        DetailsBadge(text: s.text, color: s.color, filled: true),
      ],
      extra: [
        if (keys.any((k) => k.isBound))
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final k in keys.where((k) => k.isBound)) KeybindChip(bind: k),
          ]),
        if (notPressed.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(l10n.commandNotPressed.toUpperCase(),
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 10, letterSpacing: 1)),
              for (final k in notPressed) KeybindChip(bind: k, muted: true),
            ],
          ),
      ],
      heading: l10n.detailsHowItRan,
      body: TraceFlow(trace: trace),
    ),
  );
}

/// A lore turn's DETAILS, from the chat or the Logs: the question, the
/// answer, and how it was answered ([LoreDetails]).
Future<void> showLoreDetails(
  BuildContext context, {
  required String question,
  required LoreReply reply,
  required DateTime at,
}) {
  final l10n = AppL10n.of(context);
  return showDialog<void>(
    context: context,
    builder: (_) => DetailsDialog(
      kind: l10n.detailsKindQuestion,
      at: at,
      title: question,
      extra: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AvaTheme.surfaceHi,
            borderRadius: BorderRadius.circular(10),
          ),
          child: SelectableText(reply.answer, style: const TextStyle(fontSize: 13, height: 1.45)),
        ),
      ],
      body: LoreDetails(reply: reply),
    ),
  );
}

/// The status a finished trace ended in, when the caller has no
/// [CommandFeedbackStatus] at hand (the Logs): withheld at injection is a
/// warning, an error anywhere a failure, a done injection success.
({Color color, String text}) commandStatusFromTrace(AppL10n l10n, CommandTrace trace) {
  if (trace.steps.any((s) => s.status == TraceStepStatus.error)) {
    return (color: AvaTheme.danger, text: l10n.commandStatusFailed);
  }
  final injection = worstTraceStep(trace, 'Win32 Injection');
  return switch (injection?.status) {
    TraceStepStatus.ok => (color: AvaTheme.ok, text: l10n.commandStatusExecuted),
    TraceStepStatus.skipped => (color: AvaTheme.warn, text: l10n.commandStatusNotInjected),
    _ => (color: AvaTheme.textDim, text: l10n.commandStatusIgnored),
  };
}

class DetailsBadge {
  const DetailsBadge({required this.text, required this.color, this.filled = false});

  final String text;
  final Color color;
  final bool filled;
}

/// The DETAILS modal: the kind and time, the title, badges, any [extra]
/// rows, then a headed [body] (a flow), scrolling when tall.
class DetailsDialog extends StatelessWidget {
  const DetailsDialog({
    super.key,
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
    this.badges = const [],
    this.extra = const [],
    this.heading,
  });

  final String kind;
  final DateTime at;
  final String title;
  final List<DetailsBadge> badges;
  final List<Widget> extra;
  final String? heading;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    String p2(int n) => n.toString().padLeft(2, '0');
    final time = '${p2(at.hour)}:${p2(at.minute)}:${p2(at.second)}';
    return Dialog(
      backgroundColor: AvaTheme.bg,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AvaTheme.textDim.withValues(alpha: 0.18)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 22, 14, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${kind.toUpperCase()} · $time',
                            style: TextStyle(
                                color: AvaTheme.textDim, fontSize: 10.5, letterSpacing: 1.5)),
                        const SizedBox(height: 6),
                        Text(title,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                        if (badges.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(spacing: 8, runSpacing: 6, children: [
                            for (final b in badges) _Badge(b),
                          ]),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: AvaTheme.textDim,
                        semanticLabel: l10n.traceClose),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Flexible(
                child: SmoothScroll(child: SingleChildScrollView(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final e in extra) ...[const SizedBox(height: 12), e],
                      const SizedBox(height: 16),
                      if (heading != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(heading!.toUpperCase(),
                              style: TextStyle(
                                  color: AvaTheme.textDim, fontSize: 10, letterSpacing: 1.5)),
                        ),
                      body,
                    ],
                  ),
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.badge);

  final DetailsBadge badge;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: badge.filled ? badge.color.withValues(alpha: 0.14) : null,
          borderRadius: BorderRadius.circular(4),
          border: badge.filled ? null : Border.all(color: badge.color.withValues(alpha: 0.45)),
        ),
        child: Text(badge.text.toUpperCase(),
            style: TextStyle(
                color: badge.color,
                fontSize: 10,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700)),
      );
}
