import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/chat_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/arrival.dart';
import 'chat_bubbles.dart';
import 'command_lane.dart' show commandStatusColor;

/// The conversation with A.V.A: the pilot's messages on the right, A.V.A's
/// answers, asks, command feedback and notes on the left, newest at the
/// bottom.
///
/// [timeline] draws it as the Assistant's timeline: a gutter on the left with
/// each message's time and a dot on a thin line (hollow grey for the pilot,
/// accent for A.V.A, the newest lit, a command's or a note's own colour).
/// [showCommands] false leaves command feedback out (the Assistant's command
/// lane shows it).
class ChatView extends ConsumerWidget {
  const ChatView({super.key, this.timeline = false, this.showCommands = true});

  final bool timeline;
  final bool showCommands;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(chatLogProvider);
    final messages = showCommands
        ? all
        : [for (final m in all) if (m is! CommandFeedback) m];
    if (timeline) return _Timeline(messages: messages);
    // No messages: nothing at all (the ask field and the wordmark say enough).
    if (messages.isEmpty) return const SizedBox.shrink();
    // Reversed: the list's start is the bottom, so the newest balloon stays
    // in view as messages arrive, with no scroll jump after each frame.
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      itemCount: messages.length,
      itemBuilder: (_, i) {
        final index = messages.length - 1 - i;
        final message = messages[index];
        final previous = index == 0 ? null : messages[index - 1];
        final sameSide = previous != null &&
            (previous is PilotMessage) == (message is PilotMessage);
        return Padding(
          key: ObjectKey(message),
          padding: EdgeInsets.only(top: previous == null ? 0 : (sameSide ? 8 : 14)),
          child: Arrival(
            at: message.at,
            thinking: avaReplies(message),
            dotsAlignment: Alignment.centerLeft,
            child: ChatBubble(message: message),
          ),
        );
      },
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.messages});

  final List<ChatMessage> messages;

  @override
  Widget build(BuildContext context) {
    if (messages.isEmpty) return const SizedBox.shrink();
    final lastAva = messages.lastIndexWhere((m) => m is! PilotMessage);
    return InChatTimeline(
      child: ListView.builder(
        reverse: true,
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 12),
        itemCount: messages.length,
        itemBuilder: (_, i) {
          final index = messages.length - 1 - i;
          final message = messages[index];
          return _TimelineRow(
            key: ObjectKey(message),
            message: message,
            latest: index == lastAva,
          );
        },
      ),
    );
  }
}

/// A.V.A's own words, the balloons her three dots stand in for at first.
bool avaReplies(ChatMessage m) => m is AvaAnswer || m is ProfileAnswer || m is LearnedFact;

const double _kTimeWidth = 44;
const double _kDotColumn = 28;

/// One message on the timeline: its time and dot in the gutter, the balloon
/// beside them. The line is drawn per row, so consecutive rows join up.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({super.key, required this.message, required this.latest});

  final ChatMessage message;
  final bool latest;

  @override
  Widget build(BuildContext context) {
    final pilot = message is PilotMessage;
    final (Color color, bool hollow) = switch (message) {
      PilotMessage() => (AvaTheme.textDim, true),
      CommandFeedback m => (commandStatusColor(m.status), false),
      LearnedFact m when m.changeId != null => (AvaTheme.ok, false),
      AvaNote() => (AvaTheme.textDim, false),
      _ => (AvaTheme.accent, false),
    };
    final glow = latest && !pilot;
    // Level with the balloon's first line (A.V.A's sit under their name).
    final dotTop = pilot ? 14.0 : 30.0;
    final t = message.at;
    final clock =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    return Stack(
      children: [
        Positioned(
          left: _kTimeWidth + _kDotColumn / 2 - 0.5,
          top: 0,
          bottom: 0,
          width: 1,
          child: ColoredBox(color: AvaTheme.textDim.withValues(alpha: 0.3)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _kTimeWidth,
                child: Padding(
                  padding: EdgeInsets.only(top: dotTop - 3),
                  child: Text(clock,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          color: AvaTheme.textDim,
                          fontSize: 10.5,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ),
              ),
              SizedBox(
                width: _kDotColumn,
                child: Padding(
                  padding: EdgeInsets.only(top: dotTop),
                  child: Center(
                    child: Container(
                      width: glow ? 11 : 9,
                      height: glow ? 11 : 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hollow ? AvaTheme.surface : color,
                        border: hollow ? Border.all(color: color, width: 1.5) : null,
                        boxShadow: glow
                            ? [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 10)]
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Arrival(
                  at: message.at,
                  thinking: avaReplies(message),
                  child: ChatBubble(message: message),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Balloons scrolling up dissolve under the wordmark instead of cutting off
/// at a line.
class TopFade extends StatelessWidget {
  const TopFade({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: child),
        IgnorePointer(
          child: Container(
            height: 16,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AvaTheme.surface,
                  AvaTheme.surface.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// An underlined tab label (the Hangar's tabs).
class PanelTabButton extends StatelessWidget {
  const PanelTabButton(
      {super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AvaTheme.accent : AvaTheme.textDim;
    return InkWell(
      mouseCursor: AvaTheme.clickable,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? AvaTheme.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(label.toUpperCase(),
            style: TextStyle(
                color: color,
                fontSize: 11,
                letterSpacing: 1.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
      ),
    );
  }
}

