import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/chat_providers.dart';
import '../../theme/ava_theme.dart';
import 'chat_bubbles.dart';

/// The conversation with A.V.A: the pilot's messages on the right, A.V.A's
/// answers, asks, command feedback and notes on the left, newest at the
/// bottom.
class ChatView extends ConsumerWidget {
  const ChatView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(chatLogProvider);
    if (messages.isEmpty) {
      return Center(
        child: Text(
          AppL10n.of(context).chatEmpty,
          textAlign: TextAlign.center,
          style: TextStyle(color: AvaTheme.textDim, letterSpacing: 0.5),
        ),
      );
    }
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
          child: ChatBubble(message: message),
        );
      },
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

/// The compact view's slice of the chat: what the pilot last said (one dim
/// line) and A.V.A's balloons after it, with the button back to the full
/// chat. Before any message, the chat's empty hint.
class LastExchange extends ConsumerWidget {
  const LastExchange({super.key, this.showExpand = true, this.maxHeight = 280});

  /// The button back to the full chat (the main page's compact view); the
  /// Hangar has no chat to go back to.
  final bool showExpand;

  /// Taller replies scroll inside this rather than push the bars away.
  final double maxHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final messages = ref.watch(chatLogProvider);
    final lastPilot = messages.lastIndexWhere((m) => m is PilotMessage);
    final said = lastPilot < 0 ? null : messages[lastPilot] as PilotMessage;
    final replies = lastPilot < 0
        ? [if (messages.isNotEmpty) messages.last]
        : messages.sublist(lastPilot + 1);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  said == null ? l10n.chatEmpty : '"${said.text}"',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 12.5),
                ),
              ),
              if (showExpand)
                IconButton(
                  icon: const Icon(Icons.unfold_more_rounded, size: 20),
                  color: AvaTheme.textDim,
                  tooltip: l10n.chatExpand,
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      ref.read(logPanelVisibleProvider.notifier).set(true),
                ),
            ],
          ),
          if (replies.isNotEmpty) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: SingleChildScrollView(
                reverse: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final m in replies)
                      Padding(
                        key: ObjectKey(m),
                        padding: const EdgeInsets.only(top: 8),
                        child: ChatBubble(message: m),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
