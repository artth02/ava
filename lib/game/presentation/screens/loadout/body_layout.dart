/// A loadout laid out like Star Citizen's character screen: the pilot in
/// the middle, the armor as square tiles in a ring on the left (helmet,
/// core, arms and legs beside the body with a wire to the part each covers;
/// undersuit and backpack outside them), the weapons on the right (each a
/// wide numbered tile with its attachment tiles under it), and the belt and
/// what the loadout adds up to below. Every tile opens the picker. The look
/// is drawn here (original frames; the pilot and icons are the author's own
/// drawings), not taken from the game.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/loadout_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../domain/loadout/gear_stats.dart';
import '../../../domain/loadout/loadout.dart';
import '../../../domain/loadout/personal_loadout.dart';
import '../../../domain/lore/item_glyph.dart';
import '../../../domain/lore/lore_entities.dart';
import '../../../domain/profile/hangar_catalog.dart';
import '../../widgets/item_glyph_icon.dart';
import '../hangar/hangar_widgets.dart';
import 'body_figure.dart';
import 'loadout_view.dart';

/// The in-game palette and type, this layout only.
abstract final class _Hud {
  static const edge = Color(0xFF4FE0A0);
  static const text = Color(0xFFE3EEF2);
  static const dim = Color(0xFF7F95A1);
  static const faint = Color(0xFF5C6E7A);
  static const panel = Color(0xD10C141A);
  static const tileTop = Color(0xFF1A2731);
  static const tileBottom = Color(0xFF111A21);
  static const line = Color(0xFF2A3D49);
  static const header = Color(0xFF121C24);
  static const figureBase = Color(0xFF0B1217);
  static const figureOutline = Color(0xFFB9CDD5);

  static const font = 'Rajdhani';
  static const mono = 'ShareTechMono';

  static TextStyle label({Color color = dim, double size = 12}) => TextStyle(
      fontFamily: font, fontSize: size, fontWeight: FontWeight.w600, letterSpacing: 1.5, color: color, height: 1.1);
  static TextStyle name({Color color = text, double size = 15}) =>
      TextStyle(fontFamily: font, fontSize: size, fontWeight: FontWeight.w600, color: color, height: 1.1);
  static TextStyle number({Color color = text, double size = 18}) =>
      TextStyle(fontFamily: mono, fontSize: size, color: color);
}

// The stage, in its own coordinates (the whole layout is scaled down to fit).
const double _tile = 124;
const double _gap = 8;
const double _outerX = 0;
const double _innerX = _tile + 12;
const Offset _figureAt = Offset(300, 16);
const double _figureScale = 0.974;
const double _weaponsX = 620;
const double _weaponsWidth = 300;
const Size _stage = Size(_weaponsX + _weaponsWidth, 640);

/// The layout's size before it's scaled: its padding round the stage, the
/// belt and the protection panel. The belt's height depends on what's worn;
/// this is a typical one, enough to choose a scale by.
const Size kBodyLayoutSize = Size(_weaponsX + _weaponsWidth + 24, 940);
const double _small = 76;

/// Where each body slot's tile sits.
const Map<BodySlot, Offset> _tileAt = {
  BodySlot.helmet: Offset(_innerX, 0),
  BodySlot.core: Offset(_innerX, _tile + _gap),
  BodySlot.arms: Offset(_innerX, 2 * (_tile + _gap)),
  BodySlot.legs: Offset(_innerX, 3 * (_tile + _gap)),
  BodySlot.undersuit: Offset(_outerX, _tile + _gap),
  BodySlot.backpack: Offset(_outerX, 2 * (_tile + _gap)),
};

/// The point on the drawing (figure coordinates) each beside-the-body tile's
/// wire ends at.
const Map<BodySlot, Offset> _hotspot = {
  BodySlot.helmet: Offset(136, 58),
  BodySlot.core: Offset(136, 170),
  BodySlot.arms: Offset(35, 300),
  BodySlot.legs: Offset(85, 452),
};

/// The parts a slot lights on the figure while hovered.
Set<BodyArea> _areasOf(BodySlot slot) => switch (slot) {
      BodySlot.helmet => {BodyArea.head},
      BodySlot.core || BodySlot.backpack => {BodyArea.torso},
      BodySlot.arms => {BodyArea.arms},
      BodySlot.legs => {BodyArea.legs},
      BodySlot.undersuit => BodyArea.values.toSet(),
    };

ItemGlyph _bodyGlyph(BodySlot s) => switch (s) {
      BodySlot.undersuit => ItemGlyph.undersuit,
      BodySlot.helmet => ItemGlyph.helmet,
      BodySlot.core => ItemGlyph.core,
      BodySlot.arms => ItemGlyph.arms,
      BodySlot.legs => ItemGlyph.legs,
      BodySlot.backpack => ItemGlyph.backpack,
    };

ItemGlyph _groupGlyph(GearGroup g) => switch (g) {
      GearGroup.armor => ItemGlyph.core,
      GearGroup.weapons => ItemGlyph.rifle,
      GearGroup.utility => ItemGlyph.multiTool,
      GearGroup.throwables => ItemGlyph.grenade,
      GearGroup.consumables => ItemGlyph.medPen,
      GearGroup.magazines => ItemGlyph.magazine,
    };

/// An empty slot's glyph, from its port's name.
ItemGlyph _slotGlyph(LoadoutSlot s) {
  if (BodySlot.ofPath(s.port.path) case final body?) return _bodyGlyph(body);
  final n = s.port.name.toLowerCase();
  if (n == 'wep_sidearm') return ItemGlyph.pistol;
  if (n == 'utility_attach_2') return ItemGlyph.knife;
  if (n.startsWith('optics')) return ItemGlyph.optic;
  if (n.startsWith('barrel')) return ItemGlyph.barrel;
  if (n.startsWith('underbarrel')) return ItemGlyph.underbarrel;
  if (n.startsWith('magazine') || n.startsWith('magattach')) return ItemGlyph.magazine;
  if (n.startsWith('oxypen') || n.startsWith('medpen')) return ItemGlyph.medPen;
  return _groupGlyph(GearGroup.values.where((g) => g.name == s.category).firstOrNull ?? GearGroup.utility);
}

/// The belt's groups, in the game's order.
const _beltGroups = [GearGroup.magazines, GearGroup.utility, GearGroup.throwables, GearGroup.consumables];

String _beltGroupLabel(AppL10n l10n, GearGroup g) => switch (g) {
      GearGroup.magazines => l10n.loadoutBeltMagazines,
      GearGroup.utility => l10n.loadoutBeltUtility,
      GearGroup.throwables => l10n.loadoutBeltThrowables,
      _ => l10n.loadoutBeltMedical,
    };

/// A belt tile's label under its group's header: where the group names it
/// already (magazines, throwables), just its number.
String? _beltLabel(GearGroup g, LoadoutSlot s) {
  if (g != GearGroup.magazines && g != GearGroup.throwables) return null;
  return RegExp(r'(\d+)$').firstMatch(s.port.name)?.group(1);
}

class BodyLayout extends ConsumerStatefulWidget {
  const BodyLayout({super.key, required this.view, required this.owned});

  final GearView view;

  /// Items in the pilot's inventory (tagged OWNED).
  final Set<String> owned;

  @override
  ConsumerState<BodyLayout> createState() => _BodyLayoutState();
}

class _BodyLayoutState extends ConsumerState<BodyLayout> {
  /// Lit by a hovered armor tile.
  Set<BodyArea> _tileHover = const {};

  /// The figure's part under the pointer.
  BodyArea? _figureHover;

  LoadoutSlot? _slotAt(String path) => widget.view.slots.where((s) => s.port.path == path).firstOrNull;

  void _pick(LoadoutSlot slot) {
    // A blocked slot only opens to take off what's still in it.
    if (slot.blocked != null && slot.itemId == null) return;
    pickGear(context, ref, widget.view, slot, widget.owned);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final v = widget.view;
    final stats = ref.watch(gearStatsProvider(v.loadout.id)).value;
    final lit = {..._tileHover, ?_figureHover};
    final belt = [
      for (final s in v.slots)
        if (_beltGroups.any((g) => g.name == s.category)) s,
    ];

    // Fixed coordinates: whoever places it scales it as a whole.
    return Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: _stage.width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.fromSize(size: _stage, child: _ring(stats, lit)),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (belt.isNotEmpty) ...[
                            _HatchedHeader(l10n.loadoutCarried),
                            const SizedBox(height: 10),
                            // Grouped like the game's belt: magazines, utility,
                            // throwables, medical.
                            Wrap(
                              spacing: 22,
                              runSpacing: 12,
                              children: [
                                for (final g in _beltGroups)
                                  if (belt.where((s) => s.category == g.name).toList() case final slots
                                      when slots.isNotEmpty)
                                    _BeltGroup(
                                      title: _beltGroupLabel(l10n, g),
                                      filled: slots.where((s) => s.itemId != null).length,
                                      tiles: [
                                        for (final s in slots)
                                          _tileFor(s, size: const Size(_small, _small), label: _beltLabel(g, s)),
                                      ],
                                    ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 20),
                    SizedBox(width: 290, child: _StatsPanel(stats: stats)),
                  ],
                ),
              ],
            ),
          ),
        );
  }

  /// The pilot, the armor ring with its wires, the weapons.
  Widget _ring(GearStats? stats, Set<BodyArea> lit) {
    final v = widget.view;
    final protection = {
      for (final MapEntry(key: area, value: p) in (stats?.protection ?? const {}).entries) area: p.damage,
    };
    final figure = kBodyFigureSize * _figureScale;
    final weapons = [
      for (final s in v.slots)
        if (s.category == GearGroup.weapons.name && s.depth == 0) s,
    ];
    final bodyTiles = {
      for (final body in _tileAt.keys) body: ?_slotAt(body.path),
    };

    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _WirePainter(
              wires: {
                for (final body in _hotspot.keys)
                  if (bodyTiles.containsKey(body))
                    body: (
                      from: _tileAt[body]! + const Offset(_tile, _tile / 2),
                      to: _figureAt + _hotspot[body]! * _figureScale,
                      filled: bodyTiles[body]!.itemId != null,
                      lit: _areasOf(body).length == 1 && lit.containsAll(_areasOf(body)),
                    ),
              },
            ),
          ),
        ),
        Positioned(
          left: _figureAt.dx,
          top: _figureAt.dy,
          child: MouseRegion(
            cursor: _figureHover == null ? MouseCursor.defer : AvaTheme.clickable,
            onHover: (e) {
              final area = bodyAreaAt(e.localPosition / _figureScale);
              if (area != _figureHover) setState(() => _figureHover = area);
            },
            onExit: (_) => setState(() => _figureHover = null),
            child: GestureDetector(
              onTapUp: (d) {
                final area = bodyAreaAt(d.localPosition / _figureScale);
                final slot = area == null ? null : _slotAt(area.piece.path);
                if (slot != null) _pick(slot);
              },
              child: CustomPaint(
                size: figure,
                painter: BodyFigurePainter(
                  image: ref.watch(pilotFigureProvider).value,
                  protection: protection,
                  backpack: _slotAt(BodySlot.backpack.path)?.itemId != null,
                  highlight: lit,
                  base: _Hud.figureBase,
                  accent: _Hud.edge,
                  outline: _Hud.figureOutline,
                ),
              ),
            ),
          ),
        ),
        for (final MapEntry(key: body, value: slot) in bodyTiles.entries)
          Positioned(
            left: _tileAt[body]!.dx,
            top: _tileAt[body]!.dy,
            child: _tileFor(
              slot,
              lit: _areasOf(body).length == 1 && lit.containsAll(_areasOf(body)),
              onHover: (on) => setState(() => _tileHover = on ? _areasOf(body) : const {}),
            ),
          ),
        Positioned(
          left: _weaponsX,
          top: 0,
          width: _weaponsWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, w) in weapons.indexed) ...[
                _tileFor(
                  w,
                  size: const Size(_weaponsWidth, 112),
                  number: i + 1,
                  weapon: stats?.weapons.where((s) => s.slotPath == w.port.path).firstOrNull,
                ),
                if (_attachmentsOf(w) case final a when a.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [for (final s in a) _tileFor(s, size: const Size(_small, _small))],
                    ),
                  ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _tileFor(
    LoadoutSlot slot, {
    Size size = const Size(_tile, _tile),
    bool lit = false,
    void Function(bool)? onHover,
    int? number,
    WeaponStats? weapon,
    String? label,
  }) =>
      _SlotTile(
        slot: slot,
        label: label ?? gearSlotLabel(AppL10n.of(context), slot.port),
        part: widget.view.parts[slot.itemId],
        owned: slot.itemId != null && widget.owned.contains(slot.itemId),
        size: size,
        lit: lit,
        number: number,
        weapon: weapon,
        onTap: () => _pick(slot),
        onHover: onHover,
      );

  /// A weapon's attachment slots (its magazine included), in order.
  List<LoadoutSlot> _attachmentsOf(LoadoutSlot weapon) => [
        for (final s in widget.view.slots)
          if (s.depth == 1 && s.port.path.startsWith('${weapon.port.path}/')) s,
      ];
}

/// A wire from each armor tile to the part of the body it covers: across,
/// then a short slant into a dot on the drawing.
class _WirePainter extends CustomPainter {
  _WirePainter({required this.wires});

  final Map<BodySlot, ({Offset from, Offset to, bool filled, bool lit})> wires;

  @override
  void paint(Canvas canvas, Size size) {
    for (final w in wires.values) {
      final color = w.lit
          ? _Hud.edge
          : w.filled
              ? _Hud.edge.withValues(alpha: 0.55)
              : _Hud.dim.withValues(alpha: 0.3);
      final paint = Paint()
        ..color = color
        ..strokeWidth = w.lit ? 1.6 : 1
        ..style = PaintingStyle.stroke;
      final knee = Offset(w.to.dx - 18, w.from.dy);
      canvas.drawPath(
        Path()
          ..moveTo(w.from.dx, w.from.dy)
          ..lineTo(knee.dx, knee.dy)
          ..lineTo(w.to.dx, w.to.dy),
        paint,
      );
      if (w.lit) canvas.drawCircle(w.to, 9, Paint()..color = _Hud.edge.withValues(alpha: 0.2));
      canvas.drawCircle(w.to, w.lit ? 4.5 : 3.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_WirePainter old) =>
      old.wires.length != wires.length || wires.entries.any((e) => old.wires[e.key] != e.value);
}

/// One group of the belt: its name and how many of its slots are filled,
/// over its tiles.
class _BeltGroup extends StatelessWidget {
  const _BeltGroup({required this.title, required this.filled, required this.tiles});

  final String title;
  final int filled;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title.toUpperCase(), style: _Hud.label(color: _Hud.text, size: 12)),
              const SizedBox(width: 8),
              Text('$filled/${tiles.length}', style: _Hud.number(color: filled > 0 ? _Hud.edge : _Hud.faint, size: 12)),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 4, runSpacing: 4, children: tiles),
        ],
      );
}

/// A section title on a hatched strip, between chevrons.
class _HatchedHeader extends StatelessWidget {
  const _HatchedHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final chevron = _Hud.label(color: _Hud.faint, size: 16);
    return CustomPaint(
      painter: const _HatchPainter(),
      child: SizedBox(
        height: 30,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Text('»»', style: chevron),
              Expanded(
                child: Text(text.toUpperCase(),
                    textAlign: TextAlign.center, style: _Hud.label(color: _Hud.text, size: 15)),
              ),
              Text('««', style: chevron),
            ],
          ),
        ),
      ),
    );
  }
}

class _HatchPainter extends CustomPainter {
  const _HatchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = _Hud.header);
    canvas.save();
    canvas.clipRect(rect);
    final stripe = Paint()
      ..strokeWidth = 6
      ..color = const Color(0x0DFFFFFF);
    for (var x = -size.height; x < size.width; x += 12) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), stripe);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HatchPainter old) => false;
}

/// One slot as a tile with two cut corners: what the slot is on top, the
/// item's picture (its type's glyph, faint, when empty) and its name below.
/// Filled tiles carry a green line along the bottom; a lit one (its body
/// part hovered) is outlined. A weapon tile is wide, numbered, with its
/// numbers under the name.
class _SlotTile extends StatelessWidget {
  const _SlotTile({
    required this.slot,
    required this.label,
    required this.part,
    required this.owned,
    required this.size,
    required this.lit,
    required this.onTap,
    this.number,
    this.weapon,
    this.onHover,
  });

  final LoadoutSlot slot;
  final String label;
  final PartOption? part;
  final bool owned;
  final Size size;
  final bool lit;
  final int? number;
  final WeaponStats? weapon;
  final VoidCallback onTap;
  final void Function(bool)? onHover;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final item = slot.itemId;
    // Blocked and empty: nothing can go here now. Blocked with something in
    // it: that thing no longer fits (left from before the rule), shown so.
    final closed = slot.blocked != null && item == null;
    final misfit = slot.blocked != null && item != null;
    final small = size.height < 90;
    final wide = size.width > size.height * 1.5;
    final cut = small ? 10.0 : 14.0;
    final shape = BeveledRectangleBorder(
      side: BorderSide(color: lit ? _Hud.edge : _Hud.line, width: lit ? 1.5 : 1),
      borderRadius: BorderRadius.only(topLeft: Radius.circular(cut), bottomRight: Radius.circular(cut)),
    );
    final pictureH = small ? size.height * 0.46 : size.height * 0.5;
    final pictureW = wide ? size.width * 0.62 : pictureH;
    final picture = item == null
        ? ItemGlyphIcon(_slotGlyph(slot), size: pictureH * 0.85, color: _Hud.dim.withValues(alpha: 0.35))
        : EntityPicture(
            kind: EntityKind.item,
            id: item,
            width: pictureW,
            height: pictureH,
            fit: BoxFit.contain,
            // The tile's ripple shows through.
            background: Colors.transparent,
          );
    final s = weapon;
    final numbers = [
      if (s?.dps case final d?) '${formatMeasureNumber(d)} DPS',
      if (s?.rateOfFire case final r?) '${formatMeasureNumber(r)} rpm',
      if (s?.range case final r?) '${formatMeasureNumber(r)} m',
    ];
    final handling = [
      if ((s?.spreadMin, s?.spreadMax) case (final lo?, final hi?))
        '${formatMeasureNumber(lo)}-${formatMeasureNumber(hi)}°',
      if (s?.zoom case final z?) s?.zoomMax == null ? '${formatMeasureNumber(z)}x' : '${formatMeasureNumber(z)}x / ${formatMeasureNumber(s!.zoomMax!)}x',
      if (s?.recoil case final r?) '${signedPercentChange(r)} recoil',
    ];

    final body = Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            if (number != null) ...[
              Container(
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Color(0xFF05080A), shape: BoxShape.circle),
                child: Text('$number', style: _Hud.number(size: 11)),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: number == null ? TextAlign.center : TextAlign.start,
                style: _Hud.label(size: small ? 9.5 : 11.5, color: lit ? _Hud.edge : _Hud.dim),
              ),
            ),
            if (owned && !small) Text(l10n.loadoutOwned, style: _Hud.label(size: 9.5, color: _Hud.edge)),
          ],
        ),
        Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: picture))),
        if (wide)
          Row(
            children: [
              Flexible(
                child: Text(
                  item == null ? l10n.hangarEmptyPort : part?.spec.name ?? item,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _Hud.name(color: item == null ? _Hud.dim : _Hud.text, size: 16),
                ),
              ),
              if (numbers.isNotEmpty) ...[
                const SizedBox(width: 10),
                Text(numbers.first, style: _Hud.number(color: _Hud.edge, size: 13)),
                for (final n in numbers.skip(1)) ...[
                  const SizedBox(width: 8),
                  Text(n, style: _Hud.number(color: _Hud.dim, size: 12)),
                ],
              ],
            ],
          ),
        // How it handles with its attachments: spread, zoom, recoil.
        if (wide && handling.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              children: [
                for (final (i, h) in handling.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Text(h, style: _Hud.number(color: _Hud.dim, size: 11)),
                ],
              ],
            ),
          ),
        if (!wide)
          Text(
            switch ((item, slot.blocked)) {
              (null, SlotBlock.noHolder) => l10n.loadoutSlotNeedsCore,
              (null, SlotBlock.covered) => l10n.loadoutSlotPartOfSuit,
              (null, null) => small ? '+' : l10n.hangarEmptyPort,
              (final id?, _) => part?.spec.name ?? id,
            },
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: _Hud.name(
              color: item == null
                  ? _Hud.faint
                  : misfit
                      ? AvaTheme.warn
                      : _Hud.text,
              size: small ? 11 : 13.5,
            ),
          ),
      ],
    );

    final tile = MouseRegion(
      onEnter: onHover == null ? null : (_) => onHover!(true),
      onExit: onHover == null ? null : (_) => onHover!(false),
      child: SizedBox.fromSize(
        size: size,
        child: Material(
          shape: shape,
          clipBehavior: Clip.antiAlias,
          color: Colors.transparent,
          child: Ink(
            decoration: ShapeDecoration(
              shape: shape,
              gradient: item == null && !lit
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [_Hud.tileTop, _Hud.tileBottom],
                    ),
              color: item == null && !lit ? const Color(0x400C141A) : null,
            ),
            child: InkWell(
              mouseCursor: closed ? SystemMouseCursors.basic : AvaTheme.clickable,
              onTap: closed ? null : onTap,
              child: Stack(
                children: [
                  Padding(padding: EdgeInsets.fromLTRB(6, small ? 5 : 8, 6, small ? 4 : 6), child: body),
                  if (item != null)
                    Positioned(
                      left: cut,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        height: 2,
                        color: misfit ? AvaTheme.warn : _Hud.edge.withValues(alpha: lit ? 1 : 0.7),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return closed ? Opacity(opacity: 0.5, child: tile) : tile;
  }
}

/// Protection per area as gauges, then the totals.
class _StatsPanel extends StatelessWidget {
  const _StatsPanel({required this.stats});

  final GearStats? stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final s = stats;
    String pct(double? v) => v == null ? '0%' : '${formatMeasureNumber(v)}%';
    final totals = <(String, String, bool)>[
      if (s?.temperature case final t?)
        (l10n.loadoutTemperature, '${formatMeasureNumber(t.min)}/${formatMeasureNumber(t.max)}°C', false),
      if (s?.radiation case final r?) (l10n.loadoutRadiation, '${formatMeasureNumber(r.capacity)} REM', false),
      if (s?.gforce case final g?) (l10n.loadoutGforce, '${g > 0 ? '+' : ''}${formatMeasureNumber(g)}%', true),
      if (s?.mass case final m?) (l10n.loadoutWeight, '${formatMeasureNumber(m)} kg', false),
      if (s?.carry case final c?) (l10n.loadoutPockets, '${formatMeasureNumber(c)} µSCU', false),
    ];
    return CustomPaint(
      painter: const _PanelPainter(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.loadoutProtection.toUpperCase(), style: _Hud.label()),
            const SizedBox(height: 8),
            for (final a in BodyArea.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    SizedBox(
                      width: 52,
                      child: Text(
                        switch (a) {
                          BodyArea.head => l10n.loadoutAreaHead,
                          BodyArea.torso => l10n.loadoutAreaTorso,
                          BodyArea.arms => l10n.loadoutAreaArms,
                          BodyArea.legs => l10n.loadoutAreaLegs,
                        }
                            .toUpperCase(),
                        style: _Hud.label(size: 11),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 6,
                        color: const Color(0xFF16222B),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: ((s?.protection[a]?.damage ?? 0) / 50).clamp(0.0, 1.0),
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(colors: [Color(0xFF2F8F6A), _Hud.edge]),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(pct(s?.protection[a]?.damage),
                          textAlign: TextAlign.right, style: _Hud.number(size: 14)),
                    ),
                  ],
                ),
              ),
            if (totals.isNotEmpty) const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                for (final (label, value, good) in totals)
                  SizedBox(
                    width: 124,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label.toUpperCase(),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: _Hud.label(size: 10.5)),
                        Text(value, style: _Hud.number(size: 15, color: good ? _Hud.edge : _Hud.text)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The stats panel's glass, its top-right corner cut, a green line on top.
class _PanelPainter extends CustomPainter {
  const _PanelPainter();

  static const _cut = 16.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width - _cut, 0)
        ..lineTo(size.width, _cut)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..color = _Hud.panel,
    );
    canvas.drawLine(
      Offset.zero,
      Offset(size.width - _cut, 0),
      Paint()
        ..strokeWidth = 2
        ..color = _Hud.edge.withValues(alpha: 0.5),
    );
  }

  @override
  bool shouldRepaint(_PanelPainter old) => false;
}
