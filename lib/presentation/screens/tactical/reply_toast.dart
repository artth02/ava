import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/chat_providers.dart';
import '../../theme/ava_theme.dart';
import 'chat_bubbles.dart';

/// How long A.V.A's reply stays over a section other than the Assistant.
const Duration kReplyToastTime = Duration(seconds: 8);

/// A.V.A's newest reply, shown for [kReplyToastTime] over the Hangar, the
/// Loadout or the Logs, so a spoken statement's "Noted: …" (and its Undo)
/// is seen without opening the Assistant. Only what arrives while it is on
/// screen: a section never opens on an old reply. A tap on the toast (off
/// its own buttons) opens the Assistant.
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

  @override
  Widget build(BuildContext context) {
    ref.listen<List<ChatMessage>>(chatLogProvider, (_, next) {
      if (next.isEmpty) return;
      final last = next.last;
      if (last is PilotMessage || identical(last, _shown)) return;
      _timer?.cancel();
      _timer = Timer(kReplyToastTime, _hide);
      setState(() => _shown = last);
    });

    final shown = _shown;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 160),
      child: shown == null
          ? const SizedBox.shrink()
          : ConstrainedBox(
              key: ObjectKey(shown),
              constraints: const BoxConstraints(maxWidth: 560),
              child: Material(
                color: AvaTheme.surfaceHi,
                elevation: 10,
                shadowColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: AvaTheme.accent.withValues(alpha: 0.35)),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  mouseCursor: AvaTheme.clickable,
                  onTap: () {
                    _hide();
                    ref.read(homeSectionProvider.notifier).state =
                        HomeSection.assistant;
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: ChatBubble(message: shown),
                  ),
                ),
              ),
            ),
    );
  }
}
