import 'package:flutter/material.dart';

import '../../../core/trace/command_trace.dart';
import '../../../game/domain/lore/lore_reply.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/ava_theme.dart';

Future<void> showLoreTraceDialog(
        BuildContext context, String question, LoreReply reply) =>
    showDialog<void>(
      context: context,
      builder: (_) => LoreTraceDialog(question: question, reply: reply),
    );

/// What actually happened for one lore turn — template draft or LLM-polished,
/// how long it took, what the pipeline understood, the fact values it drew
/// on, and — when polished — the draft the LLM reworded, right under the
/// reply so any wording drift shows side by side. No diagram: lore's shape
/// (retrieve → decide → synthesize) doesn't fit `CommandTraceDialog`'s fixed
/// mic-to-injection pipeline layout, so this is its own, simpler dialog.
class LoreTraceDialog extends StatelessWidget {
  const LoreTraceDialog({super.key, required this.question, required this.reply});

  final String question;
  final LoreReply reply;

  String _outcomeText(AppL10n l10n) => switch (reply.outcome) {
        LoreOutcome.answered => l10n.loreTraceOutcomeAnswered,
        LoreOutcome.asked => l10n.loreTraceOutcomeAsked,
        LoreOutcome.taught => l10n.loreTraceOutcomeTaught,
        LoreOutcome.notFound => l10n.loreTraceOutcomeNotFound,
        LoreOutcome.cancelled => l10n.loreTraceOutcomeCancelled,
        LoreOutcome.expired => l10n.loreTraceOutcomeExpired,
        LoreOutcome.noted => l10n.loreTraceOutcomeNoted,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final polished = reply.mode == LoreReplyMode.polished;

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(l10n.loreTraceTitle,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 16)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: l10n.traceClose,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(question,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 13)),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AvaTheme.surfaceHi,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(reply.answer, style: const TextStyle(fontSize: 13)),
                      ),
                      if (polished && reply.draft != null) ...[
                        const SizedBox(height: 6),
                        Text(l10n.loreTraceDraft,
                            style: TextStyle(
                                color: AvaTheme.textDim,
                                fontSize: 11,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(reply.draft!,
                            style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
                      ],
                      const SizedBox(height: 14),
                      _Row(
                        label: l10n.loreTraceMode,
                        child: _Badge(
                          color: polished ? AvaTheme.accent : AvaTheme.textDim,
                          text: polished ? l10n.loreTraceModePolished : l10n.loreTraceModeTemplate,
                        ),
                      ),
                      _Row(label: l10n.loreTraceOutcome, child: Text(_outcomeText(l10n))),
                      if (reply.understood != null)
                        _Row(
                          label: l10n.loreTraceUnderstood,
                          child: Text(reply.understood!, style: const TextStyle(fontSize: 12)),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(l10n.loreLatencyMs(reply.latency.inMilliseconds),
                            style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
                      ),
                      if (reply.sources.isNotEmpty)
                        _Row(
                          label: l10n.loreTraceSources,
                          child: Text(reply.sources.join(', ')),
                        ),
                      if (reply.stages.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(l10n.loreTraceStages,
                            style: TextStyle(
                                color: AvaTheme.textDim,
                                fontSize: 11,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        for (final stage in reply.stages) _StageRow(stage),
                      ],
                      if (reply.usedFacts.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(l10n.loreTraceUsedFacts,
                            style: TextStyle(
                                color: AvaTheme.textDim,
                                fontSize: 11,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        for (final fact in reply.usedFacts)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('• $fact', style: const TextStyle(fontSize: 12)),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(label,
                style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
          ),
          Expanded(child: DefaultTextStyle.merge(style: const TextStyle(fontSize: 12), child: child)),
        ],
      ),
    );
  }
}

/// One timed stage: its name, how long it took (or that it was skipped) and
/// what it did. A failed stage (a rejected polish) is flagged.
class _StageRow extends StatelessWidget {
  const _StageRow(this.stage);

  final TraceStep stage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final skipped = stage.status == TraceStepStatus.skipped;
    final color = switch (stage.status) {
      TraceStepStatus.error => AvaTheme.warn,
      TraceStepStatus.skipped || TraceStepStatus.disabled => AvaTheme.textDim,
      TraceStepStatus.ok => null,
    };
    final time = skipped || stage.durationMs == null
        ? l10n.loreTraceStageSkipped
        : l10n.loreLatencyMs(stage.durationMs!);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(stage.label, style: TextStyle(fontSize: 12, color: color)),
          ),
          SizedBox(
            width: 64,
            child: Text(time,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 12,
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(stage.detail,
                style: TextStyle(fontSize: 11, color: color ?? AvaTheme.textDim)),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(text,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}
