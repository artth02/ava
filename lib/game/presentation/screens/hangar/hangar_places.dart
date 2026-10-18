/// Where the pilot keeps cargo and items: the Hangar's place picker (in the
/// top bar on Cargo and Items) and the filter both sections apply.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/hangar_providers.dart';
import '../../../../presentation/providers/profile_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../domain/lore/lore_entities.dart';
import '../../../domain/profile/pilot_profile.dart';
import 'hangar_widgets.dart';

enum PlaceSection { cargo, items }

/// Whether something kept at [locationId] (null: nowhere said) shows under
/// the picked [place] (null: every place, '': nowhere said).
bool inPlace(String? place, String? locationId) =>
    place == null || (place.isEmpty ? locationId == null : locationId == place);

/// What [section] holds at each place: location id ('' for nowhere said)
/// → SCU or item count.
Map<String, double> amountsByPlace(PilotSnapshot pilot, PlaceSection section) {
  final out = <String, double>{};
  switch (section) {
    case PlaceSection.cargo:
      for (final c in pilot.cargo) {
        out[c.locationId ?? ''] = (out[c.locationId ?? ''] ?? 0) + c.scu;
      }
    case PlaceSection.items:
      for (final i in pilot.inventory) {
        out[i.locationId ?? ''] = (out[i.locationId ?? ''] ?? 0) + i.quantity;
      }
  }
  return out;
}

String placeAmount(AppL10n l10n, PlaceSection section, double v) => switch (section) {
  PlaceSection.cargo => l10n.hangarScu(hangarNumber(v)),
  PlaceSection.items => l10n.hangarItemCount(v.round()),
};

/// The place [hangarPlaceProvider] holds, if the pilot still has it; else
/// every place.
String? openPlace(PilotSnapshot pilot, String? chosen) {
  if (chosen == null) return null;
  if (chosen.isEmpty) return chosen;
  return pilot.placesInUse.any((p) => p.locationId == chosen) ? chosen : null;
}

/// The place Cargo or Items shows, as a chip ("Teasa Spaceport · 48 SCU");
/// a tap lists every place with what is kept there, "All locations", "No
/// location" when something is kept nowhere said, "Add a location", and
/// "Remove" for an empty place.
class PlaceSwitcher extends ConsumerWidget {
  const PlaceSwitcher({super.key, required this.section});

  final PlaceSection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final pilot = ref.watch(pilotSnapshotProvider).value ?? PilotSnapshot.empty;
    final places = pilot.placesInUse;
    final amounts = amountsByPlace(pilot, section);
    final total = amounts.values.fold(0.0, (a, b) => a + b);
    final open = openPlace(pilot, ref.watch(hangarPlaceProvider));
    final openName = switch (open) {
      null => l10n.hangarAllPlaces,
      '' => l10n.hangarNoPlace,
      final id => places.firstWhere((p) => p.locationId == id).name,
    };
    final openSub = open == null
        ? '${placeAmount(l10n, section, total)} · ${l10n.hangarPlaceCount(places.length)}'
        : placeAmount(l10n, section, amounts[open] ?? 0);
    void pick(String? place) => ref.read(hangarPlaceProvider.notifier).state = place;

    Widget option(String? place, String name, double amount) => MenuItemButton(
      leadingIcon: Icon(
        place == null ? Icons.layers_outlined : Icons.place_outlined,
        size: 18,
        color: place == open ? AvaTheme.accent : AvaTheme.textDim,
      ),
      trailingIcon: Text(placeAmount(l10n, section, amount), style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
      onPressed: () => pick(place),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          name,
          style: TextStyle(fontWeight: FontWeight.w600, color: place == open ? AvaTheme.accent : null),
        ),
      ),
    );

    final removable =
        open != null &&
        open.isNotEmpty &&
        (amountsByPlace(pilot, PlaceSection.cargo)[open] ?? 0) == 0 &&
        (amountsByPlace(pilot, PlaceSection.items)[open] ?? 0) == 0;
    return MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      menuChildren: [
        option(null, l10n.hangarAllPlaces, total),
        if (amounts.containsKey('')) option('', l10n.hangarNoPlace, amounts['']!),
        const Divider(height: 1),
        for (final p in places) option(p.locationId, p.name, amounts[p.locationId] ?? 0),
        if (places.isNotEmpty) const Divider(height: 1),
        MenuItemButton(
          leadingIcon: Icon(Icons.add, color: AvaTheme.accent),
          onPressed: () => _addPlace(context, ref),
          child: Text(
            l10n.hangarAddPlace,
            style: TextStyle(color: AvaTheme.accent, fontWeight: FontWeight.w600),
          ),
        ),
        if (removable)
          MenuItemButton(
            leadingIcon: Icon(Icons.delete_outline, color: AvaTheme.danger),
            onPressed: () async {
              await ref.read(hangarEditProvider)([RemovePlace(open)], '$openName removed');
              pick(null);
            },
            child: Text(l10n.hangarRemovePlace(openName), style: TextStyle(color: AvaTheme.danger)),
          ),
      ],
      builder: (context, controller, _) => Material(
        color: AvaTheme.surfaceHi,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AvaTheme.accent.withValues(alpha: 0.5)),
        ),
        child: InkWell(
          mouseCursor: AvaTheme.clickable,
          borderRadius: BorderRadius.circular(12),
          onTap: () => controller.isOpen ? controller.close() : controller.open(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AvaTheme.accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    open == null ? Icons.layers_outlined : Icons.place_outlined,
                    size: 20,
                    color: AvaTheme.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(openName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(openSub, style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
                  ],
                ),
                const SizedBox(width: 6),
                Icon(Icons.expand_more, size: 18, color: AvaTheme.textDim),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Asks which place (one with storage), adds it and opens it.
  Future<void> _addPlace(BuildContext context, WidgetRef ref) async {
    final l10n = AppL10n.of(context);
    final place = await showEntitySearch(context, kind: EntityKind.location, title: l10n.hangarAddPlace);
    if (place == null) return;
    await ref.read(hangarEditProvider)([
      AddPlace(locationId: place.id, name: place.name),
    ], '${place.name} added as a place');
    ref.read(hangarPlaceProvider.notifier).state = place.id;
  }
}
