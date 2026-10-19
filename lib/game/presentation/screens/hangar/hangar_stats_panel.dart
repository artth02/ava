/// The loadout editor's right column: what the ship as the pilot has it
/// adds up to ([ShipReadout]) and its power pips ([PowerPipsCard]), both
/// from [loadoutStatsProvider] (the pips fitted into the plant's output).
/// Moving a pip re-runs the simulation at once; nothing is saved (session
/// state).
library;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/hangar_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../domain/loadout/loadout_simulator.dart';
import '../../../domain/lore/item_glyph.dart';
import '../../../domain/profile/hangar_catalog.dart';
import '../../../../presentation/widgets/hover_toast.dart';
import '../../widgets/item_glyph_icon.dart';
import 'hangar_widgets.dart';

String _num1(double v) => hangarNumber(double.parse(v.toStringAsFixed(1)));

BoxDecoration _card() => BoxDecoration(
      color: AvaTheme.surfaceHi,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AvaTheme.textDim.withValues(alpha: 0.12)),
    );

Widget _heading(String text) => Text(text.toUpperCase(),
    style: TextStyle(color: AvaTheme.textDim, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700));

/// "As fitted": the guns' damage, how hard the coolers work, the
/// signatures, the radar's aim assist, shields and quantum, with the pips
/// as set. A value the corpus doesn't hold yet shows a dash and says so.
class ShipReadout extends ConsumerWidget {
  const ShipReadout({super.key, required this.ownedShipId});

  final String ownedShipId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final stats = ref.watch(loadoutStatsProvider(ownedShipId));
    if (stats == null) return const SizedBox.shrink();
    final quantum = stats.mode == PowerMode.quantum;
    // Past 100% when the heat outruns the coolers. With every cooler off
    // there is nothing to divide by, so the heat is set against what the
    // coolers make with every pip on, and the line says they are off.
    final coolersOff = stats.coolingGenerated == 0 && stats.coolingCapacity > 0;
    final against = coolersOff ? stats.coolingCapacity : stats.coolingGenerated;
    final load = against > 0 ? stats.coolingUsed / against : null;
    final coolingText = switch (load) {
      final l? => '${hangarNumber((l * 100).roundToDouble())}%',
      null when stats.coolingUsed > 0 => '∞%', // no cooler at all
      null => '—',
    };
    final reach = stats.aimAssistMax;
    final speed = stats.quantumSpeed;
    final spool = stats.quantumSpool;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(l10n.hangarReadoutTitle),
          const SizedBox(height: 12),
          // The signatures on one line, as the game's power screen shows them.
          // Always one line: each shrinks a little in a narrow card.
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final (kind, value, label) in [
                ('ir', stats.ir, l10n.hangarStatIr),
                ('em', stats.em, l10n.hangarStatEm),
                ('cs', stats.crossSection, l10n.hangarStatCs),
              ])
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _Signal(kind: kind, value: value, label: label),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AvaTheme.textDim.withValues(alpha: 0.16)),
          const SizedBox(height: 12),
          _BarRow(
            icon: const _Glyph(ItemGlyph.cooler),
            label: l10n.hangarStatCooling,
            fill: load ?? (stats.coolingUsed > 0 ? 1 : 0),
            value: coolingText,
            warn: stats.overCooling,
            sub: '${l10n.hangarUsedOf(_num1(stats.coolingUsed), _num1(against))} · '
                '${coolersOff ? l10n.hangarCoolersOff : stats.overCooling ? l10n.hangarCoolingOver : l10n.hangarCoolingOk}',
          ),
          const SizedBox(height: 10),
          _BarRow(
            icon: const _Glyph(ItemGlyph.radar),
            label: l10n.hangarStatAimAssist,
            fill: reach == null ? 0 : reach / kAimAssistBarScale,
            value: reach == null ? '—' : '${hangarNumber(reach.roundToDouble())} m',
            sub: switch (stats.aimAssistMin) {
              _ when reach == null => l10n.hangarNotInData,
              final min? => l10n.hangarAimAssistFrom(hangarNumber(min.roundToDouble())),
              null => null,
            },
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AvaTheme.textDim.withValues(alpha: 0.16)),
          const SizedBox(height: 12),
          // Shields and quantum side by side; the one the mode runs is tinted.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ModeBox(
                    icon: const _Glyph(ItemGlyph.shield),
                    label: l10n.hangarStatShields,
                    live: !quantum,
                    value: quantum ? l10n.hangarShieldsOff : hangarNumber(stats.shieldHp),
                    unit: quantum ? null : 'HP',
                    sub: quantum ? l10n.hangarShieldsOffSub : l10n.hangarRegen(_num1(stats.shieldRegen)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ModeBox(
                    icon: const _Glyph(ItemGlyph.quantumDrive),
                    label: l10n.hangarStatQuantum,
                    live: quantum,
                    value: speed == null ? '—' : hangarNumber((speed / 1e6).roundToDouble()),
                    unit: speed == null ? null : 'Mm/s',
                    sub: switch (spool) {
                      _ when speed == null => l10n.hangarNotInData,
                      final s? => l10n.hangarQuantumSpool(_num1(s)),
                      null => null,
                    },
                  ),
                ),
              ],
            ),
          ),
          if (stats.unknownParts.isNotEmpty) ...[
            const SizedBox(height: 10),
            _Note(l10n.hangarUnknownParts(stats.unknownParts.length)),
          ],
        ],
      ),
    );
  }
}

/// How far the strongest radar in the game reaches with aim assist
/// (measured on the corpus, 2026-10-18: 569 to 5,313 m over 63 radars): a
/// full aim assist bar.
const kAimAssistBarScale = 5313.0;

/// "7.8k" past a thousand, else the whole number.
String _compact(double v) =>
    v >= 1000 ? '${hangarNumber((v / 100).round() / 10)}k' : hangarNumber(v.roundToDouble());

/// One signature: its game icon, the value, its short name.
class _Signal extends StatelessWidget {
  const _Signal({required this.kind, required this.value, required this.label});

  /// `ir`, `em` or `cs` (`assets/game/icons/sig_<kind>.svg`).
  final String kind;

  /// Null: not in the data yet.
  final double? value;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$label ${value == null ? '—' : hangarNumber(value!.roundToDouble())}',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SvgPicture.asset('assets/game/icons/sig_$kind.svg',
                width: 20, height: 20, colorFilter: ColorFilter.mode(AvaTheme.accent, BlendMode.srcIn)),
            const SizedBox(width: 7),
            Text(value == null ? '—' : _compact(value!),
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
            const SizedBox(width: 5),
            Text(label, style: TextStyle(color: AvaTheme.textDim, fontSize: 10.5, letterSpacing: 1.2)),
          ],
        ),
      );
}

/// A stat on a bar: its icon and name, the bar, the value at the end, and
/// a line under it.
class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.icon,
    required this.label,
    required this.fill,
    required this.value,
    this.sub,
    this.warn = false,
  });

  final Widget icon;
  final String label;

  /// 0-1; past 1 shows full.
  final double fill;
  final String value;
  final String? sub;
  final bool warn;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              icon,
              const SizedBox(width: 6),
              SizedBox(
                width: 92,
                child: Text(label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AvaTheme.textDim, fontSize: 10.5, letterSpacing: 1.2)),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: fill.clamp(0, 1).toDouble(),
                    minHeight: 6,
                    color: warn ? AvaTheme.danger : AvaTheme.accent,
                    backgroundColor: AvaTheme.textDim.withValues(alpha: 0.16),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(value,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: warn ? AvaTheme.danger : null,
                      fontFeatures: const [FontFeature.tabularFigures()])),
            ],
          ),
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(left: 117, top: 3),
              child: Text(sub!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
            ),
        ],
      );
}

/// A readout tile's part icon.
class _Glyph extends StatelessWidget {
  const _Glyph(this.glyph);

  final ItemGlyph glyph;

  @override
  Widget build(BuildContext context) => ItemGlyphIcon(glyph, size: 13, color: AvaTheme.textDim);
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.warn = false});

  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(color: warn ? AvaTheme.warn : AvaTheme.textDim, fontSize: 12));
}

/// The ship's power as the game's power screen shows it: the plant's
/// segments, then a vertical column of pips per draw with its part's icon
/// under it. Pips never go past what the plant makes: a tap that would is
/// cut to the free segments and says so.
class PowerPipsCard extends ConsumerStatefulWidget {
  const PowerPipsCard({super.key, required this.ownedShipId, required this.parts, required this.labelOf});

  final String ownedShipId;

  /// The parts on the ship, by id: a column is named after its part.
  final Map<String, PartOption> parts;

  /// A port path as the editor labels it ("Shield generator left").
  final String Function(String path) labelOf;

  @override
  ConsumerState<PowerPipsCard> createState() => _PowerPipsCardState();
}

class _PowerPipsCardState extends ConsumerState<PowerPipsCard> {
  String? _note;

  /// What each part switched off had, to give it back when switched on.
  final _lastOn = <String, double>{};

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final stats = ref.watch(loadoutStatsProvider(widget.ownedShipId));
    if (stats == null) return const SizedBox.shrink();
    final mode = ref.watch(powerModeProvider);
    final key = (ownedShipId: widget.ownedShipId, mode: mode);
    final chosen = ref.watch(pipsProvider(key));
    final glyphs = ref.watch(itemGlyphsProvider).value ?? const {};
    final generated = stats.powerGenerated;
    final free = generated - stats.powerUsed;
    // In the game's order; a specialized part (tractor, salvage, mining) last.
    final drawn = [for (final c in stats.consumers) if (c.max > 0) c];
    final columns = [...drawn]..sort((a, b) {
        final byType = _pipRank(a.type) - _pipRank(b.type);
        return byType != 0 ? byType : drawn.indexOf(a) - drawn.indexOf(b);
      });

    String nameOf(PowerUse c) => c.path == kWeaponPoolPath
        ? l10n.hangarWeaponsPool
        : (widget.parts[c.itemId]?.spec.name ?? c.itemId ?? c.path);

    void setPip(PowerUse c, double target) {
      final room = c.allocated + (free > 0 ? free : 0);
      // Under its least a part is off.
      var v = target < c.min - 1e-9 ? 0.0 : target.clamp(c.min, c.max).toDouble();
      String? note;
      // No plant on record: nothing to fit into.
      if (generated > 0 && v > room + 1e-9) {
        // Too little free to run it at all: it stays as it is.
        v = room < c.min - 1e-9 ? c.allocated : room.clamp(c.min, c.max).toDouble();
        note = l10n.hangarNoPowerLeft(hangarNumber(generated));
      }
      // The first pip set takes the whole spread as it stands, so freeing
      // one leaves it free instead of handing it to another part.
      final next = {for (final d in stats.consumers) d.path: d.allocated, ...chosen, c.path: v};
      ref.read(pipsProvider(key).notifier).state = next;
      setState(() => _note = note);
    }

    // The icon switches a part off (its pips freed) and back on as it was.
    void toggle(PowerUse c) {
      if (c.allocated > 1e-9) {
        _lastOn[c.path] = c.allocated;
        setPip(c, 0);
      } else {
        setPip(c, _lastOn[c.path] ?? (c.min > 0 ? c.min : c.max));
      }
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _heading(l10n.hangarPips),
              Text('${_num1(stats.powerUsed)} / ${_num1(generated)}',
                  style: const TextStyle(fontSize: 13, fontFeatures: [FontFeature.tabularFigures()])),
              if (generated > 0)
                Text(
                  stats.overPower
                      ? l10n.hangarShortBy(_num1(-free))
                      : free > 0.05
                          ? l10n.hangarPowerFree(_num1(free))
                          : l10n.hangarPowerAllUsed,
                  style: TextStyle(
                      fontSize: 12,
                      color: stats.overPower
                          ? AvaTheme.danger
                          : free > 0.05
                              ? AvaTheme.accent
                              : AvaTheme.warn),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in PowerMode.values)
                ChoiceChip(
                  label: Text(m == PowerMode.shields ? l10n.hangarModeShields : l10n.hangarModeQuantum),
                  selected: mode == m,
                  onSelected: (_) {
                    ref.read(powerModeProvider.notifier).state = m;
                    setState(() => _note = null);
                  },
                ),
              // Always there; nothing to undo until a pip is set by hand.
              TextButton(
                onPressed: chosen.isEmpty
                    ? null
                    : () {
                        ref.read(pipsProvider(key).notifier).state = const {};
                        setState(() => _note = null);
                      },
                child: Text(l10n.hangarPipsReset),
              ),
            ],
          ),
          if (generated > 0 && generated <= 80) ...[
            const SizedBox(height: 12),
            _PlantSegments(generated: generated.round(), used: stats.powerUsed),
          ],
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, box) {
            // The columns share the card's width; too many to fit, they keep
            // their least width and scroll sideways.
            final fits = columns.isNotEmpty && columns.length * _kColumnMinWidth <= box.maxWidth;
            final slot = fits ? box.maxWidth / columns.length : _kColumnMinWidth;
            final row = Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final c in columns)
                  _PipColumn(
                    key: ValueKey(c.path),
                    use: c,
                    free: free,
                    name: nameOf(c),
                    title: switch (c.type) {
                      _ when c.path == kWeaponPoolPath => nameOf(c),
                      // The flight controller's draw is what the game's power screen calls thrusters.
                      'FlightController' => l10n.hangarPipThrusters,
                      _ => widget.labelOf(c.path),
                    },
                    glyph: c.path == kWeaponPoolPath
                        ? ItemGlyph.shipWeapon
                        : c.type == 'FlightController'
                            ? ItemGlyph.mainThruster
                            : glyphs[c.itemId],
                    width: slot,
                    onSet: (v) => setPip(c, v),
                    onToggle: () => toggle(c),
                  ),
              ],
            );
            return fits ? row : SingleChildScrollView(scrollDirection: Axis.horizontal, child: row);
          }),
          if (_note != null) ...[
            const SizedBox(height: 6),
            _Note(_note!, warn: true),
          ],
          if (stats.overPower) ...[
            const SizedBox(height: 6),
            _Note(l10n.hangarOverPower(_num1(stats.powerUsed - generated)), warn: true),
          ],
        ],
      ),
    );
  }
}

/// Where a draw's column stands, as the game's power screen lists them.
int _pipRank(String type) => switch (type) {
      'WeaponGun' => 0,
      'FlightController' => 1,
      'Shield' => 2,
      'QuantumDrive' => 3,
      'Radar' => 4,
      'LifeSupportGenerator' => 5,
      'Cooler' => 6,
      _ => 7,
    };

/// The plant's output as a row of segments, those in use lit.
class _PlantSegments extends StatelessWidget {
  const _PlantSegments({required this.generated, required this.used});

  final int generated;
  final double used;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        // As wide as the card when it can be; wraps when the segments are many.
        final w = ((box.maxWidth - (generated - 1) * 3) / generated).clamp(10.0, 28.0).floorToDouble();
        return Wrap(
        spacing: 3,
        runSpacing: 3,
        children: [
          for (var i = 1; i <= generated; i++)
            Container(
              width: w,
              height: 8,
              decoration: BoxDecoration(
                color: i <= used + 1e-9 ? AvaTheme.accent : AvaTheme.textDim.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      );
      });
}

/// A pip column's least width (a pip and its gutter), and how tall its pips
/// stand at most, narrow and with room to spare: a big draw gets thinner pips.
const _kColumnMinWidth = 34.0;
const _kColumnHeight = 104.0;
const _kColumnHeightWide = 150.0;

/// One draw's pips, bottom up, with its part's icon under them: lit up to
/// what it's given, dimmed below its least (it needs those to run), dashed
/// past what the plant has free. A tap sets it there; a tap on the top lit
/// one takes that one off. Hovering it names it in a [HoverToast] above.
class _PipColumn extends StatefulWidget {
  const _PipColumn({
    super.key,
    required this.use,
    required this.free,
    required this.name,
    required this.title,
    required this.glyph,
    required this.width,
    required this.onSet,
    required this.onToggle,
  });

  final PowerUse use;
  final double free;

  /// The part ("Bracer"); the toast's second line when it differs from [title].
  final String name;

  /// What it is on the ship ("Cooler left"): the toast's first line.
  final String title;
  final ItemGlyph? glyph;

  /// Its share of the row; its pips widen with it.
  final double width;
  final ValueChanged<double> onSet;

  /// A tap on the icon: off, or back on.
  final VoidCallback onToggle;

  @override
  State<_PipColumn> createState() => _PipColumnState();
}

class _PipColumnState extends State<_PipColumn> {
  final _toast = OverlayPortalController();
  final _link = LayerLink();

  @override
  Widget build(BuildContext context) {
    final use = widget.use;
    final boxes = use.max.ceil();
    final level = use.allocated.ceil();
    final wide = widget.width >= 64;
    final height = wide ? _kColumnHeightWide : _kColumnHeight;
    final cell = ((height - (boxes - 1) * 3) / boxes).clamp(3.0, wide ? 18.0 : 12.0);
    final cellWidth = (widget.width * 0.55).clamp(24.0, 56.0);
    final off = use.allocated <= 1e-9 && use.max > 0;
    final adjustable = use.adjustable;
    return MouseRegion(
      onEnter: (_) => setState(_toast.show),
      onExit: (_) => setState(_toast.hide),
      child: CompositedTransformTarget(
        link: _link,
        child: OverlayPortal(
          controller: _toast,
          overlayChildBuilder: (_) => Positioned(
            left: 0,
            top: 0,
            child: CompositedTransformFollower(
              link: _link,
              showWhenUnlinked: false,
              targetAnchor: Alignment.topCenter,
              followerAnchor: Alignment.bottomCenter,
              offset: const Offset(0, -4),
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: HoverToast(
                    title: widget.title,
                    detail: widget.name == widget.title ? null : widget.name,
                    color: AvaTheme.accent,
                  ),
                ),
              ),
            ),
          ),
          child: Semantics(
            label: widget.title == widget.name ? widget.name : '${widget.title}, ${widget.name}',
            value: '${hangarNumber(use.allocated)} / ${hangarNumber(use.max)}',
            child: SizedBox(
              width: widget.width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                      off
                          ? AppL10n.of(context).hangarPipOff
                          : '${hangarNumber(double.parse(use.allocated.toStringAsFixed(1)))}/${hangarNumber(double.parse(use.max.toStringAsFixed(1)))}',
                      style: TextStyle(
                          color: use.allocated > 0 ? AvaTheme.accent : AvaTheme.textDim,
                          fontSize: 10.5,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                  const SizedBox(height: 6),
                  for (var i = boxes; i >= 1; i--)
                    Padding(
                      padding: EdgeInsets.only(bottom: i == 1 ? 0 : 3),
                      child: _PipCell(
                        width: cellWidth,
                        height: cell,
                        on: i <= level,
                        locked: i <= use.min + 1e-9,
                        reachable: i - use.allocated <= widget.free + 1e-9,
                        onTap: !adjustable
                            ? null
                            : () => widget.onSet(i == level ? i - 1.0 : i.toDouble()),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Semantics(
                    button: true,
                    toggled: !off,
                    child: GestureDetector(
                      onTap: widget.onToggle,
                      child: MouseRegion(
                        cursor: AvaTheme.clickable,
                        child: Opacity(
                          opacity: off ? 0.4 : 1,
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: widget.glyph == null
                                ? Icon(Icons.bolt, size: 18, color: AvaTheme.textDim)
                                : ItemGlyphIcon(widget.glyph!,
                                    size: 20, color: use.allocated > 0 ? AvaTheme.text : AvaTheme.textDim),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PipCell extends StatelessWidget {
  const _PipCell({
    required this.width,
    required this.height,
    required this.on,
    required this.locked,
    required this.reachable,
    required this.onTap,
  });

  final double width;
  final double height;
  final bool on;
  final bool locked;
  final bool reachable;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dashed = !on && !reachable;
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: onTap == null ? MouseCursor.defer : AvaTheme.clickable,
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: on
                ? AvaTheme.accent.withValues(alpha: locked ? 0.45 : 0.9)
                : dashed
                    ? Colors.transparent
                    : AvaTheme.textDim.withValues(alpha: 0.16),
            border: dashed ? Border.all(color: AvaTheme.textDim.withValues(alpha: 0.3)) : null,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

/// The turrets' share in [DamageCard]: told apart from the pilot's cyan in
/// lightness as well as hue.
const _kTurretColor = Color(0xFF5B8DEF);

/// What the ship hits with, as fitted: every gun's DPS or one volley
/// (burst), split between the pilot's guns and the crew's turrets, then the
/// ordnance fired at once. A ship with no turrets has no turret row; one
/// with no bombs, no bomb row.
class DamageCard extends ConsumerStatefulWidget {
  const DamageCard({super.key, required this.ownedShipId, required this.parts});

  final String ownedShipId;

  /// The parts on the ship, by id: the guns are named after them.
  final Map<String, PartOption> parts;

  @override
  ConsumerState<DamageCard> createState() => _DamageCardState();
}

class _DamageCardState extends ConsumerState<DamageCard> {
  bool _burst = false;

  /// "2 × Breakneck S4 Gatling, 1 × Tormenter S3 Repeater".
  String _guns(List<String> ids) {
    final counts = <String, int>{};
    for (final id in ids) {
      final name = widget.parts[id]?.spec.name ?? id;
      counts[name] = (counts[name] ?? 0) + 1;
    }
    return [for (final e in counts.entries) '${e.value} × ${e.key}'].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final stats = ref.watch(loadoutStatsProvider(widget.ownedShipId));
    if (stats == null) return const SizedBox.shrink();
    final pilot = _burst ? stats.alpha : stats.dps;
    final crew = _burst ? stats.crewAlpha : stats.crewDps;
    final total = pilot + crew;

    String share(double v) => l10n.hangarDamageShare(total <= 0 ? '0' : '${(v / total * 100).round()}');
    String sub(double v, double sustained) =>
        _burst ? share(v) : l10n.hangarDamageSustained(share(v), _num1(sustained));

    final guns = [
      if (stats.pilotGuns.isNotEmpty)
        (
          color: AvaTheme.accent,
          name: l10n.hangarDamagePilot,
          what: _guns(stats.pilotGuns),
          value: pilot,
          sub: sub(pilot, stats.dpsSustained),
        ),
      if (stats.crewGuns.isNotEmpty)
        (
          color: _kTurretColor,
          name: l10n.hangarDamageTurrets,
          what: _guns(stats.crewGuns),
          value: crew,
          sub: sub(crew, stats.crewSustained),
        ),
    ];
    final ordnance = [
      if (stats.missiles > 0)
        (
          name: l10n.hangarDamageMissiles,
          what: l10n.hangarDamageMissilesSub(stats.missiles),
          value: hangarNumber(stats.missileDamage),
        ),
      if (stats.bombs > 0)
        (
          name: l10n.hangarDamageBombs,
          what: stats.bombDamage == null
              ? '${l10n.hangarDamageBombsSub(stats.bombs)} · ${l10n.hangarNotInData}'
              : l10n.hangarDamageBombsSub(stats.bombs),
          value: stats.bombDamage == null ? '—' : hangarNumber(stats.bombDamage!),
        ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The same chips as the pips' mode switch; they wrap when narrow.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Padding(padding: const EdgeInsets.only(right: 4), child: _heading(l10n.hangarDamageTitle)),
              for (final burst in const [false, true])
                ChoiceChip(
                  label: Text(burst ? l10n.hangarDamageBurst : l10n.hangarDamageDps),
                  selected: _burst == burst,
                  onSelected: (_) => setState(() => _burst = burst),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(guns.isEmpty ? '—' : _num1(total),
                  style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: AvaTheme.accent,
                      fontFeatures: const [FontFeature.tabularFigures()])),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(_burst ? l10n.hangarDamageBurstCaption : l10n.hangarDamageDpsCaption,
                    style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
              ),
            ],
          ),
          if (total > 0) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 8,
                child: Row(
                  children: [
                    for (final g in guns)
                      if (g.value > 0)
                        Expanded(flex: (g.value / total * 1000).round(), child: ColoredBox(color: g.color)),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          for (final (i, g) in guns.indexed)
            _DamageRow(
              stripe: i.isOdd,
              dot: g.color,
              name: g.name,
              what: g.what,
              value: _num1(g.value),
              sub: g.sub,
            ),
          if (ordnance.isNotEmpty) ...[
            const SizedBox(height: 8),
            Divider(height: 1, color: AvaTheme.textDim.withValues(alpha: 0.16)),
            const SizedBox(height: 8),
            for (final (i, o) in ordnance.indexed)
              _DamageRow(stripe: i.isOdd, dot: AvaTheme.warn, name: o.name, what: o.what, value: o.value),
          ],
        ],
      ),
    );
  }
}

class _DamageRow extends StatelessWidget {
  const _DamageRow({
    required this.stripe,
    required this.dot,
    required this.name,
    required this.what,
    required this.value,
    this.sub,
  });

  final bool stripe;
  final Color dot;
  final String name;
  final String what;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: stripe ? Colors.white.withValues(alpha: 0.03) : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Container(
                width: 8, height: 8, decoration: BoxDecoration(color: dot, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  Text(what,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
                  if (sub != null)
                    Text(sub!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(value, style: const TextStyle(fontSize: 14, fontFeatures: [FontFeature.tabularFigures()])),
          ],
        ),
      );
}

/// Shields or quantum in the readout: tinted while the power mode runs it.
class _ModeBox extends StatelessWidget {
  const _ModeBox({
    required this.icon,
    required this.label,
    required this.live,
    required this.value,
    this.unit,
    this.sub,
  });

  final Widget icon;
  final String label;
  final bool live;
  final String value;
  final String? unit;
  final String? sub;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: live ? AvaTheme.accent.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                icon,
                const SizedBox(width: 5),
                Flexible(
                  child: Text(label.toUpperCase(),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AvaTheme.textDim, fontSize: 10.5, letterSpacing: 1.2)),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: value,
                    style: TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700, color: live ? null : AvaTheme.textDim)),
                if (unit != null)
                  TextSpan(text: ' $unit', style: TextStyle(fontSize: 11, color: AvaTheme.textDim)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (sub != null)
              Text(sub!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
          ],
        ),
      );
}
