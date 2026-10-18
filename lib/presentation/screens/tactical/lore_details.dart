import 'package:flutter/material.dart';

import '../../../core/trace/command_trace.dart';
import '../../../game/domain/lore/lore_reply.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/ava_theme.dart';

/// How a lore turn ended, in words.
String loreOutcomeText(AppL10n l10n, LoreOutcome outcome) => switch (outcome) {
      LoreOutcome.answered => l10n.loreTraceOutcomeAnswered,
      LoreOutcome.asked => l10n.loreTraceOutcomeAsked,
      LoreOutcome.taught => l10n.loreTraceOutcomeTaught,
      LoreOutcome.notFound => l10n.loreTraceOutcomeNotFound,
      LoreOutcome.cancelled => l10n.loreTraceOutcomeCancelled,
      LoreOutcome.expired => l10n.loreTraceOutcomeExpired,
      LoreOutcome.noted => l10n.loreTraceOutcomeNoted,
    };

/// A lore answer's DETAILS, the body of its [DetailsDialog]: how it ended and
/// how it was drafted, what A.V.A understood (as chips), the stages it went
/// through as a flow (each one's dot, what it did, its share of the time and
/// its time), the total, the draft before an LLM polish, the facts used and
/// the sources. The command card's DETAILS ([TraceFlow]) in the lore's shape.
class LoreDetails extends StatelessWidget {
  const LoreDetails({super.key, required this.reply});

  final LoreReply reply;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final polished = reply.mode == LoreReplyMode.polished;
    final answered = reply.outcome == LoreOutcome.answered;
    final understood = [
      for (final part in (reply.understood ?? '').split(' · '))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    final total = reply.latency.inMilliseconds;

    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _Badge(
                text: loreOutcomeText(l10n, reply.outcome),
                color: answered ? AvaTheme.ok : AvaTheme.textDim,
                filled: true,
              ),
              _Badge(
                text: polished ? l10n.loreTraceModePolished : l10n.loreTraceModeTemplate,
                color: polished ? AvaTheme.accent : AvaTheme.textDim,
              ),
            ],
          ),
          if (understood.isNotEmpty) ...[
            const SizedBox(height: 14),
            _Heading(l10n.loreTraceUnderstood),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final u in understood) _UnderstoodChip(u)],
            ),
          ],
          if (reply.stages.isNotEmpty) ...[
            const SizedBox(height: 14),
            _Heading(l10n.loreHowAnswered),
            Stack(
              children: [
                // The line through the stages' dots.
                Positioned(
                  left: _kDotX - 0.5,
                  top: 12,
                  bottom: 12,
                  width: 1,
                  child: ColoredBox(color: AvaTheme.textDim.withValues(alpha: 0.3)),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final s in reply.stages) _StageRow(stage: s, total: total),
                  ],
                ),
              ],
            ),
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                border: Border(
                    top: BorderSide(color: AvaTheme.textDim.withValues(alpha: 0.12))),
              ),
              child: Row(
                children: [
                  const SizedBox(width: _kGutter),
                  Expanded(
                    child: Text(l10n.traceTotal.toUpperCase(),
                        style: TextStyle(
                            color: AvaTheme.textDim, fontSize: 10.5, letterSpacing: 1)),
                  ),
                  Text(l10n.loreLatencyMs(total),
                      style: TextStyle(
                          color: AvaTheme.text,
                          fontSize: 10.5,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ],
              ),
            ),
          ],
          if (polished && reply.draft != null) ...[
            const SizedBox(height: 14),
            _Heading(l10n.loreTraceDraft),
            Text(reply.draft!, style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
          ],
          if (reply.usedFacts.isNotEmpty) ...[
            const SizedBox(height: 14),
            _Heading(l10n.loreTraceUsedFacts),
            for (final fact in reply.usedFacts)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text('• $fact', style: const TextStyle(fontSize: 12)),
              ),
          ],
          if (reply.sources.isNotEmpty) ...[
            const SizedBox(height: 14),
            _Heading(l10n.loreTraceSources),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in reply.sources)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AvaTheme.bg.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(s,
                        style: TextStyle(color: AvaTheme.textDim, fontSize: 11.5)),
                  ),
              ],
            ),
          ],
        ],
    );
  }
}

const double _kGutter = 34; // dot column + gap
const double _kDotX = 12;
const double _kTitleWidth = 118;
const double _kBarWidth = 80;
const double _kTimeWidth = 64;

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Text(text.toUpperCase(),
            style: TextStyle(color: AvaTheme.textDim, fontSize: 10, letterSpacing: 1.5)),
      );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color, this.filled = false});

  final String text;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: filled ? color.withValues(alpha: 0.14) : null,
          borderRadius: BorderRadius.circular(4),
          border: filled ? null : Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Text(text.toUpperCase(),
            style: TextStyle(
                color: color, fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
      );
}

/// One "key: value" part of what was understood, the key dimmed.
class _UnderstoodChip extends StatelessWidget {
  const _UnderstoodChip(this.part);

  final String part;

  @override
  Widget build(BuildContext context) {
    final colon = part.indexOf(':');
    final key = colon < 0 ? null : part.substring(0, colon).trim();
    final value = colon < 0 ? part : part.substring(colon + 1).trim();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AvaTheme.bg.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AvaTheme.accent.withValues(alpha: 0.3)),
      ),
      child: Text.rich(
        TextSpan(children: [
          if (key != null)
            TextSpan(text: '$key ', style: TextStyle(color: AvaTheme.textDim)),
          TextSpan(text: value),
        ]),
        style: const TextStyle(fontSize: 12),
      ),
    );
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({required this.stage, required this.total});

  final TraceStep stage;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final ms = stage.status == TraceStepStatus.ok ? stage.durationMs : null;
    // A rejected polish is a warning, not a failure: the draft stands.
    final color = switch (stage.status) {
      TraceStepStatus.ok => AvaTheme.ok,
      TraceStepStatus.error => AvaTheme.warn,
      TraceStepStatus.skipped || TraceStepStatus.disabled => AvaTheme.textDim,
    };
    final hollow = ms == null && stage.status != TraceStepStatus.error;
    final share = ms == null || total <= 0 ? 0.0 : ms / total;
    final time = ms != null
        ? l10n.loreLatencyMs(ms)
        : l10n.loreTraceStageSkipped.toUpperCase();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: _kGutter,
            child: Padding(
              padding: const EdgeInsets.only(left: _kDotX - 5),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hollow ? AvaTheme.surfaceHi : color,
                    border: hollow ? Border.all(color: color, width: 1.5) : null,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: _kTitleWidth,
            child: Text(stage.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(stage.detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: _kBarWidth,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: Container(
                height: 3,
                color: AvaTheme.bg,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: share == 0 ? 0 : share.clamp(0.04, 1.0),
                  child: ColoredBox(color: color),
                ),
              ),
            ),
          ),
          SizedBox(
            width: _kTimeWidth,
            child: Text(time,
                textAlign: TextAlign.right,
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
    );
  }
}
