import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/telemetry_providers.dart';
import '../../../presentation/theme/ava_theme.dart';
import '../../../presentation/widgets/settings_card.dart';
import '../../../presentation/widgets/smooth_scroll.dart';
import '../../../presentation/widgets/soft_scroll_edges.dart';
import '../../domain/telemetry/telemetry_link.dart';

/// Game-configuration section for CIG's telemetry service: the switch, the
/// passphrase and whether the game answers.
class LiveDataConfigView extends ConsumerStatefulWidget {
  const LiveDataConfigView({super.key});

  @override
  ConsumerState<LiveDataConfigView> createState() => _LiveDataConfigViewState();
}

class _LiveDataConfigViewState extends ConsumerState<LiveDataConfigView> {
  final _passphrase = TextEditingController();

  @override
  void dispose() {
    _passphrase.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref.read(telemetryPassphraseProvider.notifier).save(_passphrase.text);
    _passphrase.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final enabled = ref.watch(telemetryEnabledProvider);
    final saved = ref.watch(telemetryPassphraseProvider) != null;
    final connection = ref.watch(telemetryProvider).value;

    return SoftScrollEdges(
      child: SmoothScroll(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 6 + MediaQuery.paddingOf(context).top, 20, 20),
          child: SettingsCard(
            label: l10n.liveDataLabel,
            children: [
              SettingsToggleRow(
                title: l10n.liveDataTitle,
                subtitle: l10n.liveDataSubtitle,
                value: enabled,
                onChanged: (on) => ref.read(telemetryEnabledProvider.notifier).set(on),
              ),
              if (enabled) ...[
                Text(l10n.liveDataSetup, style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _passphrase,
                        obscureText: true,
                        enableSuggestions: false,
                        autocorrect: false,
                        onSubmitted: (_) => _save(),
                        decoration: InputDecoration(
                          labelText: l10n.liveDataPassphrase,
                          hintText: saved ? l10n.liveDataPassphraseSaved : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton(onPressed: _save, child: Text(l10n.liveDataSave)),
                  ],
                ),
                if (connection != null) _Status(connection),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One line saying where the connection stands.
class _Status extends StatelessWidget {
  const _Status(this.connection);

  final TelemetryConnection connection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final connected = connection.status == TelemetryStatus.connected;
    final text = switch (connection.status) {
      TelemetryStatus.off => null,
      TelemetryStatus.gameNotRunning => l10n.liveDataGameNotRunning,
      TelemetryStatus.passphraseNeeded => l10n.liveDataPassphraseNeeded,
      TelemetryStatus.connecting => l10n.liveDataConnecting,
      TelemetryStatus.connected => [
          l10n.liveDataConnected,
          ?connection.state?.ship?.name,
          ?connection.state?.place?.name,
        ].join(' · '),
      TelemetryStatus.frozen => l10n.liveDataFrozen,
      TelemetryStatus.passphraseRefused => l10n.liveDataRefused,
      TelemetryStatus.notOffered => l10n.liveDataNotOffered,
    };
    if (text == null) return const SizedBox.shrink();
    return Row(
      children: [
        Icon(connected ? Icons.sensors : Icons.sensors_off,
            size: 18, color: connected ? Theme.of(context).colorScheme.primary : AvaTheme.textDim),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ],
    );
  }
}
