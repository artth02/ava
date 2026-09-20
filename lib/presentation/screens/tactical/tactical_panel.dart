import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/ava_state_logo.dart';
import '../../widgets/ava_voice_bars.dart';
import 'console_log_view.dart';
import 'dev_query_field.dart';
import 'last_command_card.dart';

/// Right-hand host panel for the active profile (spec §5): the wordmark, the
/// last-command card and the voice bars — plus, unless hidden with the card's
/// Logs toggle, the log stream with its dev command field. Game configuration
/// opens from the game's row in the sidebar; voice settings from the sidebar's
/// Settings row.
///
/// The voice bars move with the toggle:
///  - logs shown:  wordmark · compact bars · card · log history · command field
///  - logs hidden: wordmark · [card · bars], the pair sitting low in the space
///    below — so there is a wide gap between the wordmark and the card, and only
///    a small one between the card and the bars
class TacticalPanel extends ConsumerWidget {
  const TacticalPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showLogs = ref.watch(logPanelVisibleProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(bottomGap: showLogs ? _kTitleGap : _kMinTitleGap),
        if (showLogs) ...[
          // No extra gap below: the strip's own canvas already leaves ~14px of
          // air above and below its resting dots.
          const Center(child: AvaVoiceBars.compact(size: _kLogoSize)),
          const LastCommandCard(),
          Expanded(
            child: Stack(
              children: [
                const Positioned.fill(child: ConsoleLogView()),
                // Replaces the hard divider under the header with a soft
                // fade, so log entries scrolling up dissolve into the header
                // instead of cutting off at a line.
                IgnorePointer(
                  child: Container(
                    height: 20,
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
            ),
          ),
          Divider(height: 1, color: AvaTheme.dividerLow),
          const Padding(
            padding: EdgeInsets.all(12),
            child: DevQueryField(),
          ),
        ] else
          // The card and the bars travel as one group, sitting low in what is
          // left below the wordmark (a wide gap above, a narrow one below). The
          // bars get a tall canvas for the wave; on a short window the canvas
          // gives way (Flexible) instead of overflowing.
          const Expanded(
            child: Align(
              alignment: Alignment(0, _kGroupBias),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LastCommandCard(),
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
const double _kTitleGap = 64; // wordmark -> what follows, with logs shown
const double _kMinTitleGap = 24; // wordmark -> the centred group, logs hidden
const double _kTightGap = 8; // card -> bars
const double _kBarsHeight = 200; // the big bars' canvas (resting dots at its middle)
const double _kGroupBias = 0.6; // card+bars group: -1 = top, 0 = centred, 1 = bottom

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
