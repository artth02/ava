import 'package:flutter/material.dart';

import '../../../game/presentation/screens/configuration_dialog.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/ava_state_logo.dart';
import 'console_log_view.dart';
import 'dev_query_field.dart';
import 'last_command_card.dart';

/// Right-hand host panel for the active profile (spec §5): the log stream +
/// its dev command field, with a header cog opening the game's Configuration
/// modal. Voice settings live in the sidebar's Settings modal.
class TacticalPanel extends StatelessWidget {
  const TacticalPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Header(),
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
                      colors: [AvaTheme.surface, AvaTheme.surface.withValues(alpha: 0)],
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
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 28),
      // The logo (text + wave bars) sets the header height; the cog is
      // Positioned.fill so it centers vertically without affecting it. The
      // logo shrinks to fit rather than run under the cog on a narrow window.
      child: Stack(
        children: [
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 48),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AvaStateLogo(size: 88),
              ),
            ),
          ),
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                icon: Icon(Icons.settings_outlined,
                    size: 20, color: AvaTheme.textDim),
                tooltip: AppL10n.of(context).configurationTitle,
                onPressed: () => showConfigurationDialog(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
