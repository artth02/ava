import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/widgets/sectioned_dialog.dart';
import 'commands_view.dart';
import 'live_data_config_view.dart';
import 'lore_config_view.dart';
import 'persona_config_view.dart';

/// The sections of the game configuration, in the order the dialog lists them.
enum ConfigSection { keybinds, lore, liveData, persona }

/// Game configuration modal, opened from the tactical panel header and from the
/// collapsed sidebar's game flyout (which names [section]). Add new
/// game-specific sections to the list below, and to [ConfigSection].
Future<void> showConfigurationDialog(
  BuildContext context, {
  ConfigSection section = ConfigSection.keybinds,
}) {
  return showSectionedDialog(
    context,
    builder: (context) {
      final l10n = AppL10n.of(context);
      return SectionedDialog(
        title: l10n.configurationTitle,
        initial: section.index,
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
          DialogSection(
            icon: Icons.theater_comedy_outlined,
            label: l10n.personaSectionLabel,
            builder: (_) => const PersonaConfigView(),
          ),
        ],
      );
    },
  );
}
