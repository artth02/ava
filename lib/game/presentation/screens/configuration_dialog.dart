import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/widgets/sectioned_dialog.dart';
import 'commands_view.dart';
import 'live_data_config_view.dart';
import 'lore_config_view.dart';

/// Game configuration modal, opened from the tactical panel header. Add new
/// game-specific sections to the list below.
Future<void> showConfigurationDialog(BuildContext context) {
  return showSectionedDialog(
    context,
    builder: (context) {
      final l10n = AppL10n.of(context);
      return SectionedDialog(
        title: l10n.configurationTitle,
        sections: [
          DialogSection(
            icon: Icons.keyboard_alt_outlined,
            label: l10n.tacticalCommands,
            builder: (_) => const CommandsView(),
          ),
          DialogSection(
            icon: Icons.travel_explore,
            label: l10n.loreSectionLabel,
            builder: (_) => const LoreConfigView(),
          ),
          DialogSection(
            icon: Icons.sensors,
            label: l10n.liveDataLabel,
            builder: (_) => const LiveDataConfigView(),
          ),
        ],
      );
    },
  );
}
