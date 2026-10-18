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
import '../../../../presentation/providers/profile_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../../presentation/widgets/hover_toast.dart';
import '../../../domain/profile/pilot_profile.dart';
import 'hangar_lists.dart';
import 'hangar_places.dart';
import 'hangar_ships_tab.dart';
import 'hangar_widgets.dart';

class HangarView extends ConsumerWidget {
  const HangarView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final tab = ref.watch(hangarTabProvider);
    final catalog = ref.watch(hangarCatalogProvider);
    final pilot = ref.watch(pilotSnapshotProvider).value ?? PilotSnapshot.empty;
    final changes = ref.watch(profileHistoryProvider).value?.length ?? 0;
    final scu = pilot.cargo.fold(0.0, (a, c) => a + c.scu);
    final items = pilot.inventory.fold(0, (a, i) => a + i.quantity);
    final sections = [
      (
        tab: HangarTab.ships,
        icon: Icons.rocket_launch_outlined,
        label: l10n.hangarTabShips,
        count: '${pilot.ships.length}',
      ),
      (
        tab: HangarTab.cargo,
        icon: Icons.inventory_2_outlined,
        label: l10n.hangarTabCargo,
        count: l10n.hangarScu(hangarNumber(scu)),
      ),
      (tab: HangarTab.items, icon: Icons.grid_view_outlined, label: l10n.hangarTabItems, count: '$items'),
      (
        tab: HangarTab.blueprints,
        icon: Icons.description_outlined,
        label: l10n.hangarTabBlueprints,
        count: '${pilot.blueprints.length}',
      ),
      (tab: HangarTab.history, icon: Icons.history, label: l10n.hangarTabHistory, count: '$changes'),
    ];

    // What the left of the bar picks: a ship on Ships, a place on Cargo and
    // Items; Blueprints and History have nothing to pick, so a title.
    final picker = switch (tab) {
      HangarTab.ships => const ShipSwitcher(),
      HangarTab.cargo => const PlaceSwitcher(section: PlaceSection.cargo),
      HangarTab.items => const PlaceSwitcher(section: PlaceSection.items),
      HangarTab.blueprints => _SectionTitle(
        title: l10n.hangarTabBlueprints,
        sub: l10n.hangarBlueprintsKnown(pilot.blueprints.length),
      ),
      HangarTab.history => _SectionTitle(title: l10n.hangarTabHistory, sub: l10n.hangarHistoryCount(changes)),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Narrow, the strip wraps under the picker.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              picker,
              _SectionStrip(
                sections: sections,
                open: tab,
                onPick: (t) => ref.read(hangarTabProvider.notifier).state = t,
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

/// A section's name where a picker would be, and what it holds.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.sub});

  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 46,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        Text(sub, style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
      ],
    ),
  );
}

/// The sections as an icon strip: the open one a filled pill with its name
/// and what it holds, the others icons that name themselves on hover.
/// History, the record of changes rather than something kept, stands a
/// little apart.
class _SectionStrip extends StatelessWidget {
  const _SectionStrip({required this.sections, required this.open, required this.onPick});

  final List<({HangarTab tab, IconData icon, String label, String count})> sections;
  final HangarTab open;
  final ValueChanged<HangarTab> onPick;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(color: AvaTheme.surfaceHi, borderRadius: BorderRadius.circular(999)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in sections) ...[
          if (s.tab == HangarTab.history) const SizedBox(width: 8),
          _StripButton(icon: s.icon, label: s.label, count: s.count, open: s.tab == open, onTap: () => onPick(s.tab)),
          const SizedBox(width: 4),
        ],
      ],
    ),
  );
}

class _StripButton extends StatelessWidget {
  const _StripButton({
    required this.icon,
    required this.label,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      label: label,
      selected: open,
      button: true,
      excludeSemantics: true,
      child: Material(
        color: open ? AvaTheme.accent : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          mouseCursor: AvaTheme.clickable,
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: open ? 16 : 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 20, color: open ? AvaTheme.bg : AvaTheme.textDim),
                  if (open) ...[
                    const SizedBox(width: 8),
                    Text(
                      label,
                      style: TextStyle(color: AvaTheme.bg, fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 6),
                    Text(count, style: TextStyle(color: AvaTheme.bg.withValues(alpha: 0.7), fontSize: 12)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return open ? button : HoverToastTarget(title: label, detail: count, child: button);
  }
}
