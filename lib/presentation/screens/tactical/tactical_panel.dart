import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/chat_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/ava_state_logo.dart';
import '../../widgets/ava_voice_bars.dart';
import 'ask_field.dart';
import 'chat_view.dart';

/// Right-hand host panel for the active profile (spec §5): the wordmark, the
/// voice bars and the conversation with A.V.A — the chat (the pilot's
/// messages, A.V.A's answers and command feedback), the log stream or the
/// Hangar, with the ask field under the chat only. Game configuration opens
/// from the game's row in the sidebar; voice settings from the sidebar's
/// Settings row.
///
/// The voice bars move with the compact switch:
///  - chat shown: wordmark · compact bars · CHAT | LOG | HANGAR (· ask field
///    on CHAT; on the Hangar tab, no wordmark or bars: the editor gets the
///    height)
///  - compact:    wordmark · [latest exchange · bars], the pair sitting low in
///    the space below — so there is a wide gap between the wordmark and the
///    exchange, and only a small one between it and the bars
class TacticalPanel extends ConsumerWidget {
  const TacticalPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showChat = ref.watch(logPanelVisibleProvider);
    final tab = ref.watch(conversationTabProvider);
    // The Hangar needs the height: the wordmark and the bars step aside (the
    // sidebar still shows what the mic is doing).
    final hangar = showChat && tab == ConversationTab.hangar;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hangar)
          const SizedBox(height: 8)
        else
          _Header(bottomGap: showChat ? _kTitleGap : _kMinTitleGap),
        if (showChat) ...[
          // No extra gap below: the strip's own canvas already leaves ~14px of
          // air above and below its resting dots.
          if (!hangar) const Center(child: AvaVoiceBars.compact(size: _kLogoSize)),
          const Expanded(child: ConversationPanel()),
          // Typing belongs to the conversation: the other tabs show what a
          // typed or spoken statement changed, not a second place to type.
          if (tab == ConversationTab.chat) ...[
            Divider(height: 1, color: AvaTheme.dividerLow),
            const Padding(
              padding: EdgeInsets.all(12),
              child: AskField(),
            ),
          ],
        ] else
          // The exchange and the bars travel as one group, sitting low in
          // what is left below the wordmark (a wide gap above, a narrow one
          // below). The bars get a tall canvas for the wave; on a short
          // window the canvas gives way (Flexible) instead of overflowing.
          const Expanded(
            child: Align(
              alignment: Alignment(0, _kGroupBias),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LastExchange(),
                  SizedBox(height: _kTightGap),
                  Flexible(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 28),
                      child: SizedBox(
                        height: _kBarsHeight,
                        child: AvaVoiceBars.fill(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

const double _kLogoSize = 88;

// Vertical rhythm.
const double _kTitleGap = 64; // wordmark -> what follows, with the chat shown
const double _kMinTitleGap = 24; // wordmark -> the centred group, compact
const double _kTightGap = 8; // exchange -> bars
const double _kBarsHeight = 200; // the big bars' canvas (resting dots at its middle)
const double _kGroupBias = 0.6; // exchange+bars group: -1 = top, 0 = centred, 1 = bottom

class _Header extends StatelessWidget {
  const _Header({required this.bottomGap});

  final double bottomGap;

  @override
  Widget build(BuildContext context) {
    // The wordmark + tagline set the header height; they shrink to fit rather
    // than overflow on a narrow window.
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: AvaStateLogo(
            size: _kLogoSize,
            subtitle: AppL10n.of(context).appTagline,
          ),
        ),
      ),
    );
  }
}
