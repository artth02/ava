/// A crafted part's quality in the Hangar: a chip on each part a blueprint
/// makes (a quality bar and "Q 820", "Q 500 Stock" when the pilot bought it), and the dialog
/// that sets it, showing what each stat becomes at that quality
/// ([propertyFactors]). Saved as a [SetPartQuality], undoable like any
/// other change.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/hangar_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../domain/loadout/loadout.dart';
import '../../../domain/loadout/part_quality.dart';
import '../../../domain/profile/pilot_profile.dart';

/// What a blueprint property is called on screen; an unknown one by its key.
String qualityPropertyLabel(AppL10n l10n, String property) => switch (property) {
      'weapon_damage' => l10n.hangarQualityDamage,
      'itemresource_coolantgeneration' => l10n.hangarQualityCoolant,
      'itemresource_powergeneration' => l10n.hangarQualityPower,
      'shield_maxhealth' => l10n.hangarQualityShield,
      'radar_maxaimassistdistance' => l10n.hangarQualityAimMax,
      'radar_minaimassistdistance' => l10n.hangarQualityAimMin,
      'health_maxhealth' => l10n.hangarQualityIntegrity,
      'quantum_speed' => l10n.hangarQualityQuantumSpeed,
      'quantum_fuelrequirement' => l10n.hangarQualityQuantumFuel,
      'weapon_tractor_maxdist' => l10n.hangarQualityTractorReach,
      'weapon_tractor_fullstrengthdist' => l10n.hangarQualityTractorFullStrength,
      'weapon_tractor_force' => l10n.hangarQualityTractorForce,
      'weapon_tractor_maxvolume' => l10n.hangarQualityTractorVolume,
      'weapon_hullscraping_efficiency' => l10n.hangarQualityScrapeEfficiency,
      'weapon_hullscraping_radius' => l10n.hangarQualityScrapeRadius,
      'weapon_hullscraping_speed' => l10n.hangarQualityScrapeSpeed,
      _ => property,
    };

class QualityChip extends ConsumerWidget {
  const QualityChip({
    super.key,
    required this.ownedShipId,
    required this.slot,
    required this.partName,
    required this.modifiers,
    this.quality,
  });

  final String ownedShipId;
  final LoadoutSlot slot;
  final String partName;
  final List<QualityModifier> modifiers;

  /// Null: store-bought (stock quality).
  final int? quality;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final crafted = quality != null;
    return Semantics(
      button: true,
      label: l10n.hangarQualityTitle(partName),
      child: InkWell(
        mouseCursor: AvaTheme.clickable,
        borderRadius: BorderRadius.circular(999),
        onTap: () => _open(context, ref),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: AvaTheme.accent.withValues(alpha: crafted ? 0.12 : 0.05),
            border: Border.all(color: AvaTheme.accent.withValues(alpha: crafted ? 0.6 : 0.3)),
          ),
          // The quality on a bar (1-1000), its number, and "Stock" for a bought part.
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  width: 30,
                  height: 4,
                  child: LinearProgressIndicator(
                    value: (quality ?? kQualityStock) / kQualityMax,
                    color: crafted ? AvaTheme.accent : AvaTheme.textDim,
                    backgroundColor: AvaTheme.textDim.withValues(alpha: 0.18),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                l10n.hangarQualityShort(quality ?? kQualityStock),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: crafted ? AvaTheme.accent : AvaTheme.text,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (!crafted) ...[
                const SizedBox(width: 5),
                Text(l10n.hangarQualityStock, style: TextStyle(fontSize: 11, color: AvaTheme.textDim)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<({int? quality})>(
      context: context,
      builder: (_) => QualityDialog(partName: partName, modifiers: modifiers, quality: quality),
    );
    if (result == null || result.quality == quality) return;
    final id = slot.itemId;
    if (id == null) return;
    await ref.read(hangarEditProvider)(
      [SetPartQuality(ownedShipId: ownedShipId, portPath: slot.port.path, itemId: id, quality: result.quality)],
      result.quality == null ? '$partName back to store quality' : '$partName set to quality ${result.quality}',
    );
  }
}

/// Crafted or bought, the quality on a slider (1-1000), and each stat's
/// factor at it, live. Pops `(quality: …)`, null quality for bought.
class QualityDialog extends StatefulWidget {
  const QualityDialog({super.key, required this.partName, required this.modifiers, this.quality});

  final String partName;
  final List<QualityModifier> modifiers;
  final int? quality;

  @override
  State<QualityDialog> createState() => _QualityDialogState();
}

class _QualityDialogState extends State<QualityDialog> {
  late bool _crafted = widget.quality != null;
  late double _q = (widget.quality ?? kQualityStock).toDouble();

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final q = _q.round();
    final factors = propertyFactors(widget.modifiers, _crafted ? q : kQualityStock);
    return AlertDialog(
      title: Text(l10n.hangarQualityTitle(widget.partName)),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              hoverColor: Colors.transparent,
              title: Text(l10n.hangarQualityCrafted),
              subtitle: Text(_crafted ? l10n.hangarQualityCraftedHint : l10n.hangarQualityBoughtHint),
              value: _crafted,
              onChanged: (on) => setState(() => _crafted = on),
            ),
            // Always there: moving it marks the part crafted.
            ...[
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: _q,
                      min: kQualityMin.toDouble(),
                      max: kQualityMax.toDouble(),
                      divisions: kQualityMax - kQualityMin,
                      label: '$q',
                      onChanged: (v) => setState(() {
                        _q = v;
                        _crafted = true;
                      }),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text('$q',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700, color: _crafted ? null : AvaTheme.textDim)),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            for (final e in factors.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(child: Text(qualityPropertyLabel(l10n, e.key))),
                    Text(
                      _percent(e.value),
                      style: TextStyle(
                        color: _better(e.key, e.value) == null
                            ? AvaTheme.textDim
                            : _better(e.key, e.value)!
                                ? AvaTheme.ok
                                : AvaTheme.warn,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.keybindCustomizeCancel)),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((quality: _crafted ? q : null)),
          child: Text(l10n.hangarQualitySave),
        ),
      ],
    );
  }

  /// Whether [factor] makes [property] better; null when it barely moves it.
  /// Less fuel per jump is better, more of anything else.
  static bool? _better(String property, double factor) {
    if ((factor - 1).abs() < 0.0005) return null;
    final up = factor > 1;
    return kLowerIsBetter.contains(property) ? !up : up;
  }

  static String _percent(double f) {
    final p = (f - 1) * 100;
    if (p.abs() < 0.05) return '±0%';
    return '${p > 0 ? '+' : '−'}${p.abs().toStringAsFixed(1)}%';
  }
}
