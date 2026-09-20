import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../widgets/sectioned_dialog.dart';
import '../tactical/voice_settings_view.dart';

Future<void> showSettingsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      final l10n = AppL10n.of(context);
      return SectionedDialog(
        title: l10n.sidebarSettings,
        sections: [
          DialogSection(
            icon: Icons.graphic_eq,
            label: l10n.tacticalSettings,
            builder: (_) => const VoiceSettingsView(),
          ),
        ],
      );
    },
  );
}
