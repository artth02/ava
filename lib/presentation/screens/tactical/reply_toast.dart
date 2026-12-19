import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/trace/command_trace.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/chat_providers.dart';
import '../../providers/voice_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/arrival.dart';
import 'chat_bubbles.dart' show gameDataNews, gameDataText;
import 'chat_view.dart' show avaReplies;
import 'reply_control.dart';

/// How long A.V.A's line stays over the dock.
const Duration kReplyToastTime = Duration(seconds: 6);

/// A.V.A's newest reply as one short line in a bubble pointing down at the
/// dock's mic, over the Hangar, the Loadout or the Logs (the Assistant shows
/// the whole conversation): the first sentence of an answer, what she said
/// when a command ran, why one didn't. A reply arrives after her three dots,
/// like in the chat; a "Noted: …" keeps its Undo. Only what arrives while it
/// is on screen, for [kReplyToastTime] (longer while it is still being said,
/// with its Stop); a tap (off the buttons) opens the Assistant.
class ReplyToast extends ConsumerStatefulWidget {
  const ReplyToast({super.key});

  @override
  ConsumerState<ReplyToast> createState() => _ReplyToastState();
}

class _ReplyToastState extends ConsumerState<ReplyToast> {
  ChatMessage? _shown;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _hide() {
    _timer?.cancel();
    if (mounted) setState(() => _shown = null);
  }

  bool _isSaying(SpokenReply? reply, ChatMessage? m) =>
      reply != null && m != null && identical(reply.message, m);

  /// The time is up; a line still being said stays until it ends.
  void _expire() {
    if (!_isSaying(ref.read(spokenReplyProvider), _shown)) _hide();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    ref.listen<List<ChatMessage>>(chatLogProvider, (_, next) {
      if (next.isEmpty) return;
      final last = next.last;
      if (last is PilotMessage || identical(last, _shown)) return;
      _timer?.cancel();
      _timer = Timer(kReplyToastTime + (avaReplies(last) ? kThinkingTime : Duration.zero), _expire);
      setState(() => _shown = last);
    });
    // Said to the end (or stopped) after its time: gone a moment later.
    ref.listen<SpokenReply?>(spokenReplyProvider, (previous, next) {
      if (_isSaying(previous, _shown) && !_isSaying(next, _shown) && !(_timer?.isActive ?? false)) {
        _timer = Timer(const Duration(seconds: 1), _hide);
      }
    });

    final shown = _shown;
    final line = shown == null ? null : shortReply(l10n, shown);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 160),
      child: shown == null || line == null
          ? const SizedBox.shrink()
          : Arrival(
              key: ObjectKey(shown),
              at: shown.at,
              thinking: avaReplies(shown),
              dotsAlignment: Alignment.bottomCenter,
              child: _Bubble(
                line: line,
                message: shown,
                undo: _undoOf(shown),
                onTap: () {
                  _hide();
                  ref.read(homeSectionProvider.notifier).state = HomeSection.assistant;
                },
              ),
            ),
    );
  }

  /// A "Noted: …" still standing: its Undo.
  VoidCallback? _undoOf(ChatMessage m) {
    if (m is! LearnedFact || m.changeId == null) return null;
    final id = m.changeId!;
    return () {
      _hide();
      ref.read(commandRunnerProvider.notifier).undoChange(id);
    };
  }
}

/// The one line the dock says for [m]; null for the pilot's own words.
String? shortReply(AppL10n l10n, ChatMessage m) => switch (m) {
      PilotMessage() => null,
      AvaAnswer(:final reply) => _firstSentence(reply.answer),
      ProfileAnswer(:final text) => _firstSentence(text),
      LearnedFact(:final text) => _firstSentence(text),
      CommandFeedback m => _commandLine(l10n, m),
      NeedsCallWordNote() => _firstSentence(l10n.chatNeedsCallWord),
      LoreUnavailableNote(:final cause) => _firstSentence(gameDataText(l10n, cause)),
      final GameDataUpdatedNote note => _firstSentence(gameDataNews(l10n, note)),
      StillWaitingNote() => _firstSentence(l10n.chatStillWaiting('')),
    };

/// What A.V.A said when the command ran (its trace's spoken reply), else
/// what ran, or why it didn't.
String _commandLine(AppL10n l10n, CommandFeedback m) {
  final spoken = m.trace.steps
      .where((s) => s.label == 'Spoken reply' && s.status == TraceStepStatus.ok && s.detail.isNotEmpty)
      .firstOrNull;
  if (spoken != null) return spoken.detail;
  return switch (m.status) {
    CommandFeedbackStatus.notInjected => l10n.dockNotSent(m.label),
    _ => m.label,
  };
}

String _firstSentence(String text) {
  final t = text.trim();
  final end = RegExp(r'[.!?](\s|$)').firstMatch(t);
  return end == null ? t : t.substring(0, end.start + 1);
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.line, required this.message, required this.onTap, this.undo});

  final String line;
  final ChatMessage message;
  final VoidCallback onTap;
  final VoidCallback? undo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: AvaTheme.surfaceHi,
            elevation: 10,
            shadowColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: AvaTheme.accent.withValues(alpha: 0.45)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              mouseCursor: AvaTheme.clickable,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('AVA',
                        style: TextStyle(
                            fontFamily: AvaTheme.logoFontFamily, fontSize: 12, letterSpacing: 2, color: AvaTheme.accent)),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(line,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, height: 1.35)),
                    ),
                    ReplyControl(
                        message: message, stopOnly: true, leading: const SizedBox(width: 10)),
                    if (undo != null) ...[
                      const SizedBox(width: 8),
                      TextButton(onPressed: undo, child: Text(l10n.chatUndo)),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // Points down at the mic.
          CustomPaint(size: const Size(14, 7), painter: _Pointer(AvaTheme.surfaceHi, AvaTheme.accent)),
        ],
      ),
    );
  }
}

class _Pointer extends CustomPainter {
  _Pointer(this.fill, this.edge);

  final Color fill;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0);
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
        path,
        Paint()
          ..color = edge.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(covariant _Pointer old) => old.fill != fill || old.edge != edge;
}
