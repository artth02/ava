/// The pilot's Hangar, the main page's third tab beside the chat and the
/// log: what A.V.A has learned about their ships (and what's fitted on
/// them), cargo, items and blueprints, editable by hand, and the history of
/// every change with Undo. A statement said aloud ("I bought a Gladius")
/// shows here at once: every section watches the profile (A.V.A's reply is in
/// the chat).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/hangar_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import 'hangar_lists.dart';
import 'hangar_ships_tab.dart';
import 'hangar_widgets.dart';

class HangarView extends ConsumerWidget {
  const HangarView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final tab = ref.watch(hangarTabProvider);
    final catalog = ref.watch(hangarCatalogProvider);
    final labels = {
      HangarTab.ships: l10n.hangarTabShips,
      HangarTab.cargo: l10n.hangarTabCargo,
      HangarTab.items: l10n.hangarTabItems,
      HangarTab.blueprints: l10n.hangarTabBlueprints,
      HangarTab.history: l10n.hangarTabHistory,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The open ship's switcher on the left (Ships only), the sections on
        // the right; narrow, the sections wrap under it.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              if (tab == HangarTab.ships) const ShipSwitcher() else const SizedBox(height: 44),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final t in HangarTab.values)
                    _SectionPill(
                      label: labels[t]!,
                      selected: tab == t,
                      onTap: () => ref.read(hangarTabProvider.notifier).state = t,
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          // History is the pilot's own record: it needs no corpus.
          child: tab == HangarTab.history
              ? const HangarHistoryTab()
              : catalog.when(
                  loading: () => const SizedBox.shrink(),
                  error: (e, _) => HangarEmpty('$e'),
                  data: (c) => c == null
                      ? HangarEmpty(l10n.hangarNoCorpus)
                      : switch (tab) {
                          HangarTab.ships => const HangarShipsTab(),
                          HangarTab.cargo => const HangarCargoTab(),
                          HangarTab.items => const HangarItemsTab(),
                          HangarTab.blueprints => const HangarBlueprintsTab(),
                          HangarTab.history => const HangarHistoryTab(),
                        },
                ),
        ),
      ],
    );
  }
}

/// A Hangar section switch: a pill, filled when open.
class _SectionPill extends StatelessWidget {
  const _SectionPill({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? AvaTheme.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            mouseCursor: AvaTheme.clickable,
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  color: selected ? AvaTheme.bg : AvaTheme.textDim,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      );
}
