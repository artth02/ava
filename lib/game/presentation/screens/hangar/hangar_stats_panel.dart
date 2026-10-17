/// The loadout editor's stats: what the ship as the pilot has it adds up to
/// in either power mode ([simulateLoadout]), and its power pips. Moving a
/// pip re-runs the simulation at once; nothing is saved (session state).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/hangar_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../domain/loadout/loadout_simulator.dart';
import '../../../domain/profile/hangar_catalog.dart';
import 'hangar_widgets.dart';

/// More segments than this and a part's pips become a slider.
const _maxPipBoxes = 16;

class LoadoutStatsPanel extends ConsumerWidget {
  const LoadoutStatsPanel({super.key, required this.ownedShipId, required this.parts, required this.labelOf});

  final String ownedShipId;

  /// The parts on the ship, by id: pip rows are named after them.
  final Map<String, PartOption> parts;

  /// A port path as the editor labels it ("Shield generator left").
  final String Function(String path) labelOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final stats = ref.watch(loadoutStatsProvider(ownedShipId));
    if (stats == null) return const SizedBox.shrink();
    final mode = ref.watch(powerModeProvider);
    final pipsKey = (ownedShipId: ownedShipId, mode: mode);
    final pips = ref.watch(pipsProvider(pipsKey));
    String num1(double v) => hangarNumber(double.parse(v.toStringAsFixed(1)));

    void setPip(PowerUse c, double value) {
      final next = {...pips};
      if (value >= c.max) {
        next.remove(c.path);
      } else {
        next[c.path] = value;
      }
      ref.read(pipsProvider(pipsKey).notifier).state = next;
    }

    final adjustable = [for (final c in stats.consumers) if (c.adjustable) c];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AvaTheme.surfaceHi, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            children: [
              for (final m in PowerMode.values)
                ChoiceChip(
                  label: Text(m == PowerMode.shields ? l10n.hangarModeShields : l10n.hangarModeQuantum),
                  selected: mode == m,
                  onSelected: (_) => ref.read(powerModeProvider.notifier).state = m,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _StatTile(
                label: l10n.hangarStatPower,
                value: l10n.hangarUsedOf(num1(stats.powerUsed), num1(stats.powerGenerated)),
                fill: stats.powerGenerated == 0 ? null : stats.powerUsed / stats.powerGenerated,
                warn: stats.overPower,
              ),
              _StatTile(
                label: l10n.hangarStatCooling,
                value: l10n.hangarUsedOf(num1(stats.coolingUsed), num1(stats.coolingGenerated)),
                fill: stats.coolingGenerated == 0 ? null : stats.coolingFraction,
                warn: stats.overCooling,
              ),
              _StatTile(label: l10n.hangarStatEm, value: hangarNumber(stats.em)),
              _StatTile(label: l10n.hangarStatIr, value: hangarNumber(stats.ir)),
              _StatTile(
                label: l10n.hangarStatDps,
                value: num1(stats.dps),
                sub: l10n.hangarSustained(num1(stats.dpsSustained)),
              ),
              _StatTile(label: l10n.hangarStatAlpha, value: num1(stats.alpha)),
              if (stats.missiles > 0)
                _StatTile(
                  label: l10n.hangarStatMissiles,
                  value: l10n.hangarMissileDamage(stats.missiles, hangarNumber(stats.missileDamage)),
                ),
              _StatTile(
                label: l10n.hangarStatShields,
                value: mode == PowerMode.quantum
                    ? l10n.hangarShieldsOff
                    : l10n.hangarShieldValue(hangarNumber(stats.shieldHp), num1(stats.shieldRegen)),
              ),
              if (stats.quantumSpeed case final speed?)
                _StatTile(label: l10n.hangarStatQuantum, value: '${hangarNumber((speed / 1000).roundToDouble())} km/s'),
            ],
          ),
          if (stats.overPower) ...[
            const SizedBox(height: 10),
            _Note(l10n.hangarOverPower(num1(stats.powerUsed - stats.powerGenerated)), warn: true),
          ],
          if (stats.overCooling) ...[
            const SizedBox(height: 6),
            _Note(l10n.hangarOverCooling, warn: true),
          ],
          if (stats.unknownParts.isNotEmpty) ...[
            const SizedBox(height: 6),
            _Note(l10n.hangarUnknownParts(stats.unknownParts.length)),
          ],
          if (adjustable.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Text(l10n.hangarPips,
                    style: TextStyle(color: AvaTheme.textDim, fontSize: 11, letterSpacing: 1.5)),
                const Spacer(),
                if (pips.isNotEmpty)
                  TextButton(
                    onPressed: () => ref.read(pipsProvider(pipsKey).notifier).state = const {},
                    child: Text(l10n.hangarPipsReset),
                  ),
              ],
            ),
            for (final c in adjustable)
              PipRow(
                key: ValueKey(c.path),
                label: c.path == kWeaponPoolPath
                    ? l10n.hangarWeaponsPool
                    : (parts[c.itemId]?.spec.name ?? c.itemId ?? c.path),
                detail: c.path == kWeaponPoolPath ? null : labelOf(c.path),
                use: c,
                onSet: (v) => setPip(c, v),
              ),
          ],
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, this.sub, this.fill, this.warn = false});

  final String label;
  final String value;
  final String? sub;

  /// A bar under the value (share of power or cooling in use).
  final double? fill;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final color = warn ? AvaTheme.danger : null;
    return SizedBox(
      width: 150,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: TextStyle(color: AvaTheme.textDim, fontSize: 10.5, letterSpacing: 1.2)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color)),
          if (sub != null) Text(sub!, style: TextStyle(color: AvaTheme.textDim, fontSize: 11.5)),
          if (fill != null) ...[
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: fill!.clamp(0, 1).toDouble(),
                minHeight: 4,
                color: warn ? AvaTheme.danger : AvaTheme.accent,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.warn = false});

  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(color: warn ? AvaTheme.warn : AvaTheme.textDim, fontSize: 12));
}

/// One draw's pips: a box per segment, the ones below its least locked on.
/// A tap on a box sets the draw to it; a tap on the top one turns it off.
class PipRow extends StatelessWidget {
  const PipRow({super.key, required this.label, this.detail, required this.use, required this.onSet});

  final String label;
  final String? detail;
  final PowerUse use;
  final ValueChanged<double> onSet;

  @override
  Widget build(BuildContext context) {
    final boxes = use.max.ceil();
    final level = use.allocated.ceil();
    String n(double v) => hangarNumber(double.parse(v.toStringAsFixed(1)));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: label),
                if (detail != null)
                  TextSpan(text: '  $detail', style: TextStyle(color: AvaTheme.textDim, fontSize: 11.5)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          if (boxes > _maxPipBoxes)
            SizedBox(
              width: 200,
              child: Slider(
                value: use.allocated,
                min: use.min,
                max: use.max,
                divisions: (use.max - use.min).round().clamp(1, 1000),
                onChanged: onSet,
              ),
            )
          else
            for (var i = 1; i <= boxes; i++)
              _PipBox(
                on: i <= level,
                locked: i <= use.min,
                onTap: () {
                  final target = i == level ? i - 1.0 : i.toDouble();
                  onSet(target.clamp(use.min, use.max).toDouble());
                },
              ),
          SizedBox(
            width: 64,
            child: Text('${n(use.allocated)} / ${n(use.max)}',
                textAlign: TextAlign.right, style: TextStyle(color: AvaTheme.textDim, fontSize: 11.5)),
          ),
        ],
      ),
    );
  }
}

class _PipBox extends StatelessWidget {
  const _PipBox({required this.on, required this.locked, required this.onTap});

  final bool on;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        mouseCursor: locked ? MouseCursor.defer : AvaTheme.clickable,
        onTap: locked ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(1.5),
          child: Container(
            width: 12,
            height: 16,
            decoration: BoxDecoration(
              color: on ? AvaTheme.accent.withValues(alpha: locked ? 0.35 : 0.85) : Colors.transparent,
              border: Border.all(color: AvaTheme.accent.withValues(alpha: 0.5)),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      );
}
