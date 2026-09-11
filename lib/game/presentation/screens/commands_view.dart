import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/intent_catalog.dart';
import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/app_providers.dart';
import '../../../presentation/theme/ava_theme.dart';

const _categoryOrder = <String>[
  'flight',
  'power',
  'quantum',
  'combat',
  'scanning',
  'ship',
  'hud',
  'seat',
  'onfoot',
];

/// Per-command on/off list. A command is only voice-runnable while enabled, and
/// only as the "[ship] + [command]" form. Off by default.
class CommandsView extends ConsumerWidget {
  const CommandsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final enabled = ref.watch(enabledCommandsProvider);
    final keymap = ref.watch(runtimeProvider).valueOrNull?.keybinds;

    String categoryLabel(String c) => switch (c) {
          'flight' => l10n.cmdCatFlight,
          'power' => l10n.cmdCatPower,
          'quantum' => l10n.cmdCatQuantum,
          'combat' => l10n.cmdCatCombat,
          'scanning' => l10n.cmdCatScanning,
          'ship' => l10n.cmdCatShip,
          'hud' => l10n.cmdCatHud,
          'seat' => l10n.cmdCatSeat,
          'onfoot' => l10n.cmdCatOnFoot,
          _ => c,
        };

    final grouped = <String, List<IntentSpec>>{};
    for (final s in kIntentCatalog) {
      grouped.putIfAbsent(s.category, () => []).add(s);
    }
    final cats = [
      ..._categoryOrder.where(grouped.containsKey),
      ...grouped.keys.where((c) => !_categoryOrder.contains(c)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
          child: Row(
            children: [
              Text(
                l10n.cmdEnabledCount(enabled.length, kIntentCatalog.length),
                style: TextStyle(color: AvaTheme.textDim, fontSize: 11),
              ),
              const Spacer(),
              TextButton(
                onPressed: () =>
                    ref.read(enabledCommandsProvider.notifier).setAll(true),
                child: Text(l10n.cmdEnableAll.toUpperCase(),
                    style: const TextStyle(fontSize: 10)),
              ),
              TextButton(
                onPressed: () =>
                    ref.read(enabledCommandsProvider.notifier).setAll(false),
                child: Text(l10n.cmdDisableAll.toUpperCase(),
                    style: const TextStyle(fontSize: 10)),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              for (final cat in cats) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                  child: Text(
                    categoryLabel(cat).toUpperCase(),
                    style: TextStyle(
                        color: AvaTheme.textDim,
                        fontSize: 10,
                        letterSpacing: 2),
                  ),
                ),
                for (final spec in grouped[cat]!)
                  _CommandRow(
                    spec: spec,
                    on: enabled.contains(spec.action),
                    keyHint: keymap?.byAction(spec.bindingId)?.rawInput ?? '',
                    onChanged: (v) => ref
                        .read(enabledCommandsProvider.notifier)
                        .toggle(spec.action, v),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CommandRow extends StatelessWidget {
  const _CommandRow({
    required this.spec,
    required this.on,
    required this.keyHint,
    required this.onChanged,
  });

  final IntentSpec spec;
  final bool on;
  final String keyHint;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Switch(
            value: on,
            onChanged: onChanged,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              spec.label,
              style: TextStyle(
                fontSize: 12.5,
                color: on ? null : AvaTheme.textDim,
              ),
            ),
          ),
          if (keyHint.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AvaTheme.surfaceHi,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(keyHint,
                  style: const TextStyle(
                      fontFamily: 'monospace', fontSize: 11)),
            ),
        ],
      ),
    );
  }
}
