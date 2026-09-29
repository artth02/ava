/// What a personal loadout adds up to (`simulateGear`): protection per body
/// area, g-force tolerance, temperature and radiation, pockets and weight,
/// and a card per weapon as its attachments change it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/loadout_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../domain/loadout/gear_stats.dart';
import '../../../domain/loadout/personal_loadout.dart';
import '../../../domain/lore/lore_entities.dart';
import '../../../domain/profile/hangar_catalog.dart';
import '../hangar/hangar_widgets.dart';

String _n(double v) => formatMeasureNumber(v);

class GearStatsPanel extends ConsumerWidget {
  const GearStatsPanel({super.key, required this.loadoutId, required this.parts});

  final String loadoutId;

  /// What the loadout's slots hold, by id (names for "limited by", cards).
  final Map<String, PartOption> parts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    // Keep the last numbers while a change recomputes them.
    final s = ref.watch(gearStatsProvider(loadoutId)).value;
    if (s == null) return const SizedBox.shrink();
    String names(List<String> ids) => ids.map((id) => parts[id]?.spec.name ?? id).join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(l10n.loadoutProtection),
        if (s.protection.isEmpty)
          _Dim(l10n.loadoutNoProtection)
        else
          _ProtectionTable(protection: s.protection),
        const SizedBox(height: 14),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            if (s.gforce case final g?)
              _Tile(label: l10n.loadoutGforce, value: '${g > 0 ? '+' : ''}${_n(g)}%'),
            if (s.temperature case final t?)
              _Tile(
                label: l10n.loadoutTemperature,
                value: '${_n(t.min)} to ${_n(t.max)} °C',
                sub: t.limitedBy.isEmpty ? null : l10n.loadoutLimitedBy(names(t.limitedBy)),
              ),
            if (s.radiation case final r?)
              _Tile(
                label: l10n.loadoutRadiation,
                value: '${_n(r.capacity)} REM',
                sub: [
                  if (r.scrub != null) '${_n(r.scrub!)} REM/s',
                  if (r.limitedBy.isNotEmpty) l10n.loadoutLimitedBy(names(r.limitedBy)),
                ].join(' · ').ifEmptyNull,
              ),
            if (s.carry case final c?) _Tile(label: l10n.loadoutPockets, value: '${_n(c)} µSCU'),
            if (s.mass case final m?)
              _Tile(
                label: l10n.loadoutWeight,
                value: '${_n(m)} kg',
                sub: s.spareMagazines == 0 ? null : l10n.loadoutSpareMagazines(s.spareMagazines),
              ),
          ],
        ),
        for (final w in s.weapons) ...[
          const SizedBox(height: 16),
          _WeaponCard(weapon: w, part: parts[w.itemId]),
        ],
        const SizedBox(height: 14),
        _Dim(l10n.loadoutHeightNote),
        const PictureCredit(padding: EdgeInsets.only(top: 8)),
      ],
    );
  }
}

extension on String {
  String? get ifEmptyNull => isEmpty ? null : this;
}

class _ProtectionTable extends StatelessWidget {
  const _ProtectionTable({required this.protection});

  final Map<BodyArea, AreaProtection> protection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    String area(BodyArea a) => switch (a) {
          BodyArea.head => l10n.loadoutAreaHead,
          BodyArea.torso => l10n.loadoutAreaTorso,
          BodyArea.arms => l10n.loadoutAreaArms,
          BodyArea.legs => l10n.loadoutAreaLegs,
        };
    final dim = TextStyle(color: AvaTheme.textDim, fontSize: 11, letterSpacing: 1);
    return Table(
      columnWidths: const {0: FlexColumnWidth(1.2), 1: FlexColumnWidth(), 2: FlexColumnWidth()},
      children: [
        TableRow(children: [
          const SizedBox.shrink(),
          Text(l10n.loadoutDamage.toUpperCase(), style: dim),
          Text(l10n.loadoutStun.toUpperCase(), style: dim),
        ]),
        for (final a in BodyArea.values)
          TableRow(children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(area(a), style: TextStyle(color: AvaTheme.textDim)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                protection[a] == null ? '0%' : '${_n(protection[a]!.damage)}%',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(protection[a]?.stun == null ? '0%' : '${_n(protection[a]!.stun!)}%'),
            ),
          ]),
      ],
    );
  }
}

class _WeaponCard extends StatelessWidget {
  const _WeaponCard({required this.weapon, this.part});

  final WeaponStats weapon;
  final PartOption? part;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final w = weapon;
    final rows = <(String, String)>[
      if (w.dps != null) ('DPS', _n(w.dps!)),
      if (w.alpha != null) (l10n.loadoutWeaponAlpha, _n(w.alpha!)),
      if (w.rateOfFire != null) (l10n.loadoutWeaponRpm, '${_n(w.rateOfFire!)} rpm'),
      if (w.magazine != null) (l10n.loadoutWeaponMagazine, _n(w.magazine!)),
      if (w.range != null) (l10n.loadoutWeaponRange, '${_n(w.range!)} m'),
      if (w.falloffStart != null) (l10n.loadoutWeaponFalloff, '${_n(w.falloffStart!)} m'),
      if (w.spreadMin != null && w.spreadMax != null)
        (l10n.loadoutWeaponSpread, '${_n(w.spreadMin!)}-${_n(w.spreadMax!)}°'),
      if (w.recoil != null) (l10n.loadoutWeaponRecoil, signedPercentChange(w.recoil!)),
      if (w.zoom != null)
        (l10n.loadoutWeaponZoom, w.zoomMax == null ? '${_n(w.zoom!)}x' : '${_n(w.zoom!)}x / ${_n(w.zoomMax!)}x'),
      if (w.projectileSpeed != null) (l10n.loadoutWeaponVelocity, '${_n(w.projectileSpeed!)} m/s'),
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AvaTheme.surfaceHi,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              EntityPicture(kind: EntityKind.item, id: w.itemId, width: 64, height: 40, fit: BoxFit.contain),
              const SizedBox(width: 10),
              Expanded(
                child: Text(part?.spec.name ?? w.itemId,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: TextStyle(color: AvaTheme.textDim, fontSize: 12.5))),
                  Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, this.sub});

  final String label;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(),
                style: TextStyle(color: AvaTheme.textDim, fontSize: 10.5, letterSpacing: 1.2)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            if (sub != null) Text(sub!, style: TextStyle(color: AvaTheme.textDim, fontSize: 11.5)),
          ],
        ),
      );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text.toUpperCase(),
            style: TextStyle(color: AvaTheme.textDim, fontSize: 11, letterSpacing: 1.5)),
      );
}

class _Dim extends StatelessWidget {
  const _Dim(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(color: AvaTheme.textDim, fontSize: 12));
}
