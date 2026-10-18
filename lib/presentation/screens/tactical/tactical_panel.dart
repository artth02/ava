import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/presentation/screens/hangar/hangar_screen.dart';
import '../../../game/presentation/screens/loadout/loadout_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/chat_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/ava_state_logo.dart';
import '../../widgets/ava_voice_bars.dart';
import 'ask_field.dart';
import 'chat_view.dart';
import 'console_log_view.dart';
import 'reply_toast.dart';
import 'section_dock.dart';

/// Right-hand host panel for the active profile (spec §5): the open section
/// over the dock that picks it (Hangar · Loadout · Assistant · Logs, see
/// [SectionDock]). Every section gets the full height above the dock; the
/// wordmark belongs to the Assistant. Game configuration opens from the
/// game's row in the sidebar; voice settings from the sidebar's Settings row.
class TacticalPanel extends ConsumerWidget {
  const TacticalPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(homeSectionProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: switch (section) {
                  HomeSection.assistant => const AssistantSection(),
                  HomeSection.hangar => const _Inset(child: HangarView()),
                  HomeSection.loadout => const _Inset(child: LoadoutView()),
                  HomeSection.logs => const _Inset(child: ConsoleLogView()),
                },
              ),
              // A.V.A's replies surface over the other sections.
              if (section != HomeSection.assistant)
                const Positioned(
                  left: 16,
                  right: 16,
                  bottom: 12,
                  child: Center(child: ReplyToast()),
                ),
            ],
          ),
        ),
        const SectionDock(),
      ],
    );
  }
}

class _Inset extends StatelessWidget {
  const _Inset({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 8), child: child);
}

/// The Assistant: the wordmark over the conversation with A.V.A (the
/// pilot's messages, A.V.A's answers and command feedback) and the ask
/// field, or the compact view.
///
///  - conversation: wordmark · chat · ask field, the compact switch top right
///  - compact:      wordmark · [latest exchange · bars], the pair sitting low
///    in the space below — so there is a wide gap between the wordmark and
///    the exchange, and only a small one between it and the bars
class AssistantSection extends ConsumerWidget {
  const AssistantSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showChat = ref.watch(logPanelVisibleProvider);
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(bottomGap: showChat ? _kTitleGap : _kMinTitleGap),
            if (showChat) ...[
              const Expanded(child: TopFade(child: ChatView())),
              Divider(height: 1, color: AvaTheme.dividerLow),
              const Padding(
                padding: EdgeInsets.all(12),
                child: AskField(),
              ),
            ] else
              // The exchange and the bars travel as one group, sitting low in
              // what is left below the wordmark (a wide gap above, a narrow
              // one below). The bars get a tall canvas for the wave; on a
              // short window the canvas gives way (Flexible) instead of
              // overflowing.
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
        ),
        if (showChat)
          Positioned(
            top: 8,
            right: 8,
            child: IconButton(
              icon: const Icon(Icons.unfold_less_rounded, size: 20),
              color: AvaTheme.textDim,
              tooltip: AppL10n.of(context).chatCollapse,
              visualDensity: VisualDensity.compact,
              onPressed: () =>
                  ref.read(logPanelVisibleProvider.notifier).set(false),
            ),
          ),
      ],
    );
  }
}

const double _kLogoSize = 88;

// Vertical rhythm.
const double _kTitleGap = 20; // wordmark -> the conversation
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
