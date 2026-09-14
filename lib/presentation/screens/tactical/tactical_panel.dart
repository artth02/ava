import 'package:flutter/material.dart';

import '../../theme/ava_theme.dart';
import '../../widgets/ava_state_logo.dart';
import 'console_log_view.dart';
import 'dev_query_field.dart';
import 'mic_level_meter.dart';

/// Right-hand host panel for the active profile (spec §5). Keybinds and
/// Voice moved into the Settings modal — this is just the log stream + its
/// dev command field now.
class TacticalPanel extends StatelessWidget {
  const TacticalPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Header(),
        Divider(height: 1, color: AvaTheme.dividerLow),
        const Expanded(child: ConsoleLogView()),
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
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          // Balances MicLevelMini's trailing width so the centered cluster
          // below sits in the middle of the header, not the middle of the
          // leftover space after it.
          SizedBox(width: 56),
          Expanded(
            child: Center(child: AvaStateLogo(size: 40)),
          ),
          MicLevelMini(),
        ],
      ),
    );
  }
}
