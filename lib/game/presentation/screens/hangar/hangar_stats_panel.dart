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
    final cooling = stats.coolingFraction;
    final tiles = [
      _Tile(
        icon: const _Glyph(ItemGlyph.shipWeapon),
        label: l10n.hangarStatDps,
        value: _num1(stats.dps),
        sub: l10n.hangarAlphaSustained(_num1(stats.alpha), _num1(stats.dpsSustained)),
      ),
      _Tile(
        icon: const _Glyph(ItemGlyph.cooler),
        label: l10n.hangarStatCooling,
        value: stats.coolingGenerated == 0 ? '—' : '${(cooling * 100).round()}%',
        sub: '${l10n.hangarUsedOf(_num1(stats.coolingUsed), _num1(stats.coolingGenerated))} · '
            '${stats.overCooling ? l10n.hangarCoolingOver : l10n.hangarCoolingOk}',
        fill: stats.coolingGenerated == 0 ? null : cooling,
        warn: stats.overCooling,
      ),
      _Tile(icon: const _Signature('em'), label: l10n.hangarStatEm, value: hangarNumber(stats.em), sub: l10n.hangarSigEm),
      _Tile(icon: const _Signature('ir'), label: l10n.hangarStatIr, value: hangarNumber(stats.ir), sub: l10n.hangarSigIr),
      _Tile(
        icon: const _Signature('cs'),
        label: l10n.hangarStatCs,
        value: stats.crossSection == null ? '—' : hangarNumber(stats.crossSection!.roundToDouble()),
        sub: stats.crossSection == null ? l10n.hangarNotInData : l10n.hangarSigCs,
      ),
      _Tile(
        icon: const _Glyph(ItemGlyph.radar),
        label: l10n.hangarStatAimAssist,
        value: stats.aimAssistMax == null ? '—' : '${hangarNumber(stats.aimAssistMax!.roundToDouble())} m',
        sub: switch (stats.aimAssistMin) {
          _ when stats.aimAssistMax == null => l10n.hangarNotInData,
          final min? => l10n.hangarAimAssistFrom(hangarNumber(min.roundToDouble())),
          null => null,
        },
      ),
      _Tile(
        icon: const _Glyph(ItemGlyph.shield),
        label: l10n.hangarStatShields,
        value: quantum ? l10n.hangarShieldsOff : '${hangarNumber(stats.shieldHp)} HP',
        sub: quantum ? l10n.hangarModeQuantum : l10n.hangarRegen(_num1(stats.shieldRegen)),
      ),
      if (stats.quantumSpeed case final speed?)
        _Tile(
            icon: const _Glyph(ItemGlyph.quantumDrive),
            label: l10n.hangarStatQuantum, value: '${hangarNumber((speed / 1000).roundToDouble())} km/s'),
      if (stats.missiles > 0)
        _Tile(
          icon: const _Glyph(ItemGlyph.missile),
          label: l10n.hangarStatMissiles,
          value: '${stats.missiles}',
          sub: l10n.hangarDamage(hangarNumber(stats.missileDamage)),
        ),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(l10n.hangarReadoutTitle),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) {
              final columns = (box.maxWidth / 150).floor().clamp(1, 4);
              final w = (box.maxWidth - (columns - 1) * 14) / columns;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [for (final t in tiles) SizedBox(width: w, child: t)],
              );
            },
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

class _Tile extends StatelessWidget {
  const _Tile({this.icon, required this.label, required this.value, this.sub, this.fill, this.warn = false});

  /// The game's icon for the stat, before its label.
  final Widget? icon;
  final String label;
  final String value;
  final String? sub;

  /// A bar under the value (share of cooling in use).
  final double? fill;
  final bool warn;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[icon!, const SizedBox(width: 5)],
              Flexible(
                child: Text(label.toUpperCase(),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AvaTheme.textDim, fontSize: 10.5, letterSpacing: 1.2)),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w700, color: warn ? AvaTheme.danger : null)),
          if (fill != null) ...[
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: fill!.clamp(0, 1).toDouble(),
                minHeight: 3,
                color: warn ? AvaTheme.danger : AvaTheme.accent,
              ),
            ),
          ],
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(sub!, style: TextStyle(color: AvaTheme.textDim, fontSize: 11.5)),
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

/// A signature's icon (`assets/game/icons/sig_{em,ir,cs}.svg`, the game's).
class _Signature extends StatelessWidget {
  const _Signature(this.kind);

  final String kind;

  @override
  Widget build(BuildContext context) => SvgPicture.asset('assets/game/icons/sig_$kind.svg',
      width: 13, height: 13, colorFilter: ColorFilter.mode(AvaTheme.textDim, BlendMode.srcIn));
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
    final columns = [for (final c in stats.consumers) if (c.max > 0) c];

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
              if (chosen.isNotEmpty)
                TextButton(
                  onPressed: () {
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
                    title: c.path == kWeaponPoolPath ? nameOf(c) : widget.labelOf(c.path),
                    glyph: c.path == kWeaponPoolPath ? ItemGlyph.shipWeapon : glyphs[c.itemId],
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
