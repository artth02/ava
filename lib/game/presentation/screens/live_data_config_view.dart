import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/telemetry_providers.dart';
import '../../../presentation/theme/ava_theme.dart';
import '../../../presentation/widgets/settings_card.dart';
import '../../../presentation/widgets/smooth_scroll.dart';
import '../../../presentation/widgets/soft_scroll_edges.dart';
import '../../domain/telemetry/telemetry_link.dart';
import 'sdk_notice.dart';
import 'spoken_warnings_section.dart';

/// Game-configuration section for CIG's telemetry service: the switch, where
/// the connection stands, the passphrase and what is spoken on its own.
class LiveDataConfigView extends ConsumerStatefulWidget {
  const LiveDataConfigView({super.key});

  @override
  ConsumerState<LiveDataConfigView> createState() => _LiveDataConfigViewState();
}

class _LiveDataConfigViewState extends ConsumerState<LiveDataConfigView> {
  final _passphrase = TextEditingController();
  bool _hidden = true;

  /// Replacing a passphrase that is already saved.
  bool _changing = false;

  @override
  void initState() {
    super.initState();
    // The Save button follows whether anything is typed.
    _passphrase.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _passphrase.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_passphrase.text.trim().isEmpty) return;
    await ref.read(telemetryPassphraseProvider.notifier).save(_passphrase.text);
    _passphrase.clear();
    if (mounted) setState(() => _changing = false);
  }

  void _cancel() {
    _passphrase.clear();
    setState(() => _changing = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final enabled = ref.watch(telemetryEnabledProvider);
    final saved = ref.watch(telemetryPassphraseProvider) != null;
    final connection = ref.watch(telemetryProvider).value;
    final asking = !saved || _changing;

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
                if (connection != null) _StatusPill(connection),
                if (asking) ...[
                  _Steps([l10n.liveDataStep1, l10n.liveDataStep2, l10n.liveDataStep3]),
                  Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _passphrase,
                          obscureText: _hidden,
                          enableSuggestions: false,
                          autocorrect: false,
                          onSubmitted: (_) => _save(),
                          decoration: InputDecoration(
                            labelText: l10n.liveDataPassphrase,
                            suffixIcon: IconButton(
                              onPressed: () => setState(() => _hidden = !_hidden),
                              tooltip: _hidden ? l10n.liveDataShow : l10n.liveDataHide,
                              icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                            ),
                          ),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: _passphrase.text.trim().isEmpty ? null : _save,
                        child: Text(l10n.liveDataSave),
                      ),
                      if (saved) TextButton(onPressed: _cancel, child: Text(l10n.liveDataCancel)),
                    ],
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: Text(l10n.liveDataSavedOnPc, style: TextStyle(color: AvaTheme.textDim, fontSize: 13)),
                      ),
                      OutlinedButton(onPressed: () => setState(() => _changing = true), child: Text(l10n.liveDataChange)),
                    ],
                  ),
                Divider(height: 1, color: Colors.white.withValues(alpha: 0.06)),
                const SpokenWarningsSection(),
              ],
              const SdkNotice(),
            ],
          ),
        ),
      ),
    );
  }
}

/// How to get the passphrase, one step to a line.
class _Steps extends StatelessWidget {
  const _Steps(this.steps);

  final List<String> steps;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 3,
        children: [
          for (final (index, step) in steps.indexed)
            Text('${index + 1}. $step', style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
        ],
      );
}

/// Where the connection stands, with a dot that says whether it is well.
class _StatusPill extends StatelessWidget {
  const _StatusPill(this.connection);

  final TelemetryConnection connection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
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
    final dot = switch (connection.status) {
      TelemetryStatus.connected => AvaTheme.ok,
      TelemetryStatus.passphraseRefused => AvaTheme.danger,
      _ => AvaTheme.warn,
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(color: AvaTheme.surfaceHi, borderRadius: BorderRadius.circular(99)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                child: const SizedBox.square(dimension: 7),
              ),
              Flexible(child: Text(text, style: const TextStyle(fontSize: 12))),
            ],
          ),
        ),
      ),
    );
  }
}
