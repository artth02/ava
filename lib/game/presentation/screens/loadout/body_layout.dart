/// A loadout the way Star Citizen's inventory shows it: a glass panel on
/// the left with what's carried (the belt, filterable) and the equipment
/// (each weapon, numbered, with its attachment slots), the body in the
/// middle under the loadout's name with its protection along the bottom,
/// and the armor as round slots on the right. Every slot opens the picker.
/// The look is drawn here (original glyphs and frames), not taken from the
/// game.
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

/// Below this width the body layout is too small to read: the list shows.
const double kBodyLayoutMinWidth = 640;

/// The in-game palette and type, this layout only.
abstract final class _Hud {
  static const edge = Color(0xFF4FE0A0);
  static const text = Color(0xFFE3EEF2);
  static const dim = Color(0xFF7F95A1);
  static const panel = Color(0xC70C141A);
  static const cellTop = Color(0xFF1A2731);
  static const cellBottom = Color(0xFF131D25);
  static const line = Color(0xFF22323D);
  static const header = Color(0xFF121C24);
  static const ring = Color(0xFF8FA6B1);
  static const figureBase = Color(0xFF0B1217);
  static const figureOutline = Color(0xFFB9CDD5);

  static const font = 'Rajdhani';
  static const mono = 'ShareTechMono';

  static TextStyle label({Color color = dim, double size = 12.5}) => TextStyle(
      fontFamily: font, fontSize: size, fontWeight: FontWeight.w600, letterSpacing: 1.6, color: color);
  static TextStyle name({Color color = text, double size = 17}) =>
      TextStyle(fontFamily: font, fontSize: size, fontWeight: FontWeight.w600, color: color, height: 1.1);
  static TextStyle number({Color color = text, double size = 20}) =>
      TextStyle(fontFamily: mono, fontSize: size, color: color);
}

// The canvas, in its own coordinates (scaled down to fit as a whole).
const double _panelWidth = 440;
const Size _stage = Size(560, 760);
const double _rightWidth = 124;
const double _figureScale = 0.8;
const double _cell = 100;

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
  final n = s.port.name.toLowerCase();
  if (n == 'wep_sidearm') return ItemGlyph.pistol;
  if (n.startsWith('optics')) return ItemGlyph.optic;
  if (n.startsWith('barrel')) return ItemGlyph.barrel;
  if (n.startsWith('underbarrel')) return ItemGlyph.underbarrel;
  if (n.startsWith('magazine')) return ItemGlyph.magazine;
  if (n.startsWith('oxypen')) return ItemGlyph.oxygen;
  return _groupGlyph(GearGroup.values.where((g) => g.name == s.category).firstOrNull ?? GearGroup.utility);
}

const _beltGroups = [GearGroup.utility, GearGroup.throwables, GearGroup.consumables, GearGroup.magazines];

const _armorOrder = [
  BodySlot.helmet,
  BodySlot.core,
  BodySlot.backpack,
  BodySlot.undersuit,
  BodySlot.arms,
  BodySlot.legs,
];

class BodyLayout extends ConsumerStatefulWidget {
  const BodyLayout({super.key, required this.view, required this.owned});

  final GearView view;

  /// Items in the pilot's inventory (tagged OWNED).
  final Set<String> owned;

  @override
  ConsumerState<BodyLayout> createState() => _BodyLayoutState();
}

class _BodyLayoutState extends ConsumerState<BodyLayout> {
  /// Lit by a hovered armor slot.
  Set<BodyArea> _slotHover = const {};

  /// The figure's part under the pointer.
  BodyArea? _figureHover;

  /// The carried group shown; null for all.
  GearGroup? _filter;

  LoadoutSlot? _slotAt(String path) => widget.view.slots.where((s) => s.port.path == path).firstOrNull;

  void _pick(LoadoutSlot slot) => pickGear(context, ref, widget.view, slot, widget.owned);

  @override
  Widget build(BuildContext context) {
    final v = widget.view;
    final stats = ref.watch(gearStatsProvider(v.loadout.id)).value;
    final lit = {..._slotHover, ?_figureHover};

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.topCenter,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.25, -0.2),
            radius: 0.9,
            colors: [Color(0xFF2B4552), Color(0xFF15232C), Color(0xFF0A1117)],
            stops: [0, 0.5, 1],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: _panelWidth, child: _panel(stats)),
              const SizedBox(width: 20),
              SizedBox.fromSize(size: _stage, child: _centre(stats, lit)),
              const SizedBox(width: 20),
              SizedBox(width: _rightWidth, child: _armorColumn(lit)),
            ],
          ),
        ),
      ),
    );
  }

  /// The glass panel: what's carried, then the equipment.
  Widget _panel(GearStats? stats) {
    final l10n = AppL10n.of(context);
    final v = widget.view;
    final groups = [for (final g in _beltGroups) if (v.slots.any((s) => s.category == g.name)) g];
    final filter = groups.contains(_filter) ? _filter : null;
    final belt = [
      for (final s in v.slots)
        if (groups.any((g) => g.name == s.category) && (filter == null || s.category == filter.name)) s,
    ];
    final weapons = [
      for (final s in v.slots)
        if (s.category == GearGroup.weapons.name && s.depth == 0) s,
    ];

    return CustomPaint(
      painter: const _PanelPainter(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 0, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (groups.isNotEmpty) ...[
              _HatchedHeader(l10n.loadoutCarried),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    _FilterButton(
                      label: l10n.loadoutFilterAll,
                      selected: filter == null,
                      onTap: () => setState(() => _filter = null),
                      icon: (color) => Icon(Icons.apps, size: 18, color: color),
                    ),
                    for (final g in groups)
                      _FilterButton(
                        label: gearGroupLabel(l10n, g),
                        selected: filter == g,
                        onTap: () => setState(() => _filter = g),
                        icon: (color) => ItemGlyphIcon(_groupGlyph(g), size: 20, color: color),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final s in belt)
                      _Cell(
                        slot: s,
                        label: gearSlotLabel(l10n, s.port),
                        part: v.parts[s.itemId],
                        size: _cell,
                        onTap: () => _pick(s),
                      ),
                  ],
                ),
              ),
            ],
            _HatchedHeader(l10n.loadoutEquipment),
            const SizedBox(height: 8),
            for (final (i, w) in weapons.indexed) ...[
              _WeaponRow(
                slot: w,
                number: i + 1,
                label: gearSlotLabel(l10n, w.port),
                part: v.parts[w.itemId],
                stats: stats?.weapons.where((s) => s.slotPath == w.port.path).firstOrNull,
                onTap: () => _pick(w),
              ),
              if (_attachmentsOf(w) case final a when a.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(30, 8, 14, 10),
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final s in a)
                        _Cell(
                          slot: s,
                          label: gearSlotLabel(l10n, s.port),
                          part: v.parts[s.itemId],
                          size: 64,
                          onTap: () => _pick(s),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// The loadout's name behind the body, the body, and what it adds up to.
  Widget _centre(GearStats? stats, Set<BodyArea> lit) {
    final l10n = AppL10n.of(context);
    final v = widget.view;
    final protection = {
      for (final MapEntry(key: area, value: p) in (stats?.protection ?? const {}).entries) area: p.damage,
    };
    final figure = kBodyFigureSize * _figureScale;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 20,
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  v.loadout.name.toUpperCase(),
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: _Hud.font,
                    fontSize: 76,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 5,
                    height: 1,
                    color: _Hud.text.withValues(alpha: 0.82),
                  ),
                ),
              ),
              if (v.loadout.wearing)
                Text(
                  l10n.loadoutWearing,
                  style: TextStyle(
                    fontFamily: _Hud.font,
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 14,
                    color: _Hud.text.withValues(alpha: 0.5),
                  ),
                ),
            ],
          ),
        ),
        Positioned(
          left: (_stage.width - figure.width) / 2,
          top: 116,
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
        Positioned(left: 0, right: 0, bottom: 0, child: _StatStrip(stats: stats)),
      ],
    );
  }

  /// The armor as round slots, top to bottom.
  Widget _armorColumn(Set<BodyArea> lit) {
    final l10n = AppL10n.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final body in _armorOrder)
            if (_slotAt(body.path) case final slot?)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _RoundSlot(
                  slot: slot,
                  glyph: _bodyGlyph(body),
                  label: gearSlotLabel(l10n, slot.port),
                  part: widget.view.parts[slot.itemId],
                  owned: slot.itemId != null && widget.owned.contains(slot.itemId),
                  lit: _areasOf(body).length == 1 && lit.containsAll(_areasOf(body)),
                  onTap: () => _pick(slot),
                  onHover: (on) => setState(() => _slotHover = on ? _areasOf(body) : const {}),
                ),
              ),
        ],
      ),
    );
  }

  /// A weapon's attachment slots (its magazine included), in order.
  List<LoadoutSlot> _attachmentsOf(LoadoutSlot weapon) => [
        for (final s in widget.view.slots)
          if (s.depth == 1 && s.port.path.startsWith('${weapon.port.path}/')) s,
      ];
}

/// The panel's glass, its corner cut, and the green line down its edge.
class _PanelPainter extends CustomPainter {
  const _PanelPainter();

  static const _cut = 26.0;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = Path()
      ..moveTo(_cut, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..lineTo(0, _cut)
      ..close();
    canvas.drawPath(shape, Paint()..color = _Hud.panel);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = _Hud.edge;
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height)
        ..lineTo(0, _cut)
        ..lineTo(_cut, 0),
      edge,
    );
    canvas.drawLine(const Offset(_cut, 0), Offset(size.width * 0.6, 0), edge..color = _Hud.edge.withValues(alpha: 0.45));
  }

  @override
  bool shouldRepaint(_PanelPainter old) => false;
}

/// A section title on a hatched strip, between chevrons.
class _HatchedHeader extends StatelessWidget {
  const _HatchedHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final chevron = _Hud.label(color: const Color(0xFF5C6E7A), size: 18);
    return CustomPaint(
      painter: const _HatchPainter(),
      child: SizedBox(
        height: 34,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Text('»»', style: chevron),
              Expanded(
                child: Text(text.toUpperCase(),
                    textAlign: TextAlign.center, style: _Hud.label(color: _Hud.text, size: 17)),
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

/// One of the carried filters: an icon in a square, green when on.
class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.label, required this.selected, required this.onTap, required this.icon});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// The icon, in the colour given.
  final Widget Function(Color) icon;

  @override
  Widget build(BuildContext context) {
    final color = selected ? _Hud.edge : _Hud.text;
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      child: Material(
        color: selected ? const Color(0xFF1E3B36) : const Color(0xFF16222B),
        shape: RoundedRectangleBorder(side: BorderSide(color: selected ? _Hud.edge : _Hud.line)),
        child: InkWell(
          mouseCursor: AvaTheme.clickable,
          onTap: onTap,
          child: SizedBox(width: 42, height: 34, child: Center(child: icon(color))),
        ),
      ),
    );
  }
}

/// A square slot: the item's picture (or the slot's glyph and a "+" when
/// empty) and its name, else the slot's.
class _Cell extends StatelessWidget {
  const _Cell({required this.slot, required this.label, required this.part, required this.size, required this.onTap});

  final LoadoutSlot slot;
  final String label;
  final PartOption? part;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final item = slot.itemId;
    final picture = size * 0.56;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: AvaTheme.clickable,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_Hud.cellTop, _Hud.cellBottom],
            ),
            border: Border.all(color: item == null ? _Hud.line : _Hud.edge.withValues(alpha: 0.55)),
          ),
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: item == null
                      ? Stack(
                          alignment: Alignment.center,
                          children: [
                            ItemGlyphIcon(_slotGlyph(slot), size: picture * 0.8, color: _Hud.dim.withValues(alpha: 0.35)),
                            const Icon(Icons.add, size: 16, color: _Hud.dim),
                          ],
                        )
                      : EntityPicture(
                          kind: EntityKind.item, id: item, width: picture, height: picture, fit: BoxFit.contain),
                ),
              ),
              // A small cell (an attachment) names its slot; the picture is the item.
              Text(
                (item == null || size < 80 ? label : part?.spec.name ?? item).toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: _Hud.label(color: item == null ? _Hud.dim : _Hud.text, size: size < 80 ? 10 : 11)
                    .copyWith(letterSpacing: 0.4),
              ),
              if (item != null && size >= 80)
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _Hud.label(size: 10).copyWith(letterSpacing: 0.4)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A weapon slot in the equipment list: its picture, what it is, its key
/// numbers, and its number in a black dot.
class _WeaponRow extends StatelessWidget {
  const _WeaponRow({
    required this.slot,
    required this.number,
    required this.label,
    required this.part,
    required this.stats,
    required this.onTap,
  });

  final LoadoutSlot slot;
  final int number;
  final String label;
  final PartOption? part;
  final WeaponStats? stats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final item = slot.itemId;
    final s = stats;
    final numbers = [
      if (s?.dps case final d?) '${formatMeasureNumber(d)} DPS',
      if (s?.rateOfFire case final r?) '${formatMeasureNumber(r)} rpm',
      if (s?.range case final r?) '${formatMeasureNumber(r)} m',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: AvaTheme.clickable,
          onTap: onTap,
          child: Container(
            height: 92,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF17232C), Color(0xFF111A21)],
              ),
              border: Border(bottom: BorderSide(color: _Hud.line)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  height: 56,
                  child: item == null
                      ? Center(child: ItemGlyphIcon(_slotGlyph(slot), size: 40, color: _Hud.dim))
                      : EntityPicture(kind: EntityKind.item, id: item, width: 96, height: 56, fit: BoxFit.contain),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label.toUpperCase(), style: _Hud.label()),
                      Text(
                        item == null ? l10n.hangarEmptyPort : part?.spec.name ?? item,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _Hud.name(color: item == null ? _Hud.dim : _Hud.text, size: 19),
                      ),
                      if (numbers.isNotEmpty)
                        Text(numbers.join('  ·  '), style: _Hud.number(color: _Hud.edge, size: 13)),
                    ],
                  ),
                ),
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: Color(0xFF05080A), shape: BoxShape.circle),
                  child: Text('$number', style: _Hud.number(size: 13)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// An armor slot: a round button with the piece's picture (its glyph when
/// empty), green-ringed when filled, the slot's name and the piece's below.
class _RoundSlot extends StatelessWidget {
  const _RoundSlot({
    required this.slot,
    required this.glyph,
    required this.label,
    required this.part,
    required this.owned,
    required this.lit,
    required this.onTap,
    required this.onHover,
  });

  final LoadoutSlot slot;
  final ItemGlyph glyph;
  final String label;
  final PartOption? part;
  final bool owned;
  final bool lit;
  final VoidCallback onTap;
  final void Function(bool) onHover;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final item = slot.itemId;
    final full = item != null;
    return MouseRegion(
      onEnter: (_) => onHover(true),
      onExit: (_) => onHover(false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: AvaTheme.clickable,
          customBorder: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.3),
                    colors: full
                        ? const [Color(0xFF24343E), Color(0xFF0F181E)]
                        : const [Color(0xFF5E7684), Color(0xFF33454F)],
                  ),
                  border: Border.all(color: full || lit ? _Hud.edge : _Hud.ring, width: 2),
                  boxShadow: [
                    if (full || lit) BoxShadow(color: _Hud.edge.withValues(alpha: lit ? 0.3 : 0.12), spreadRadius: 4),
                    const BoxShadow(color: Color(0x73000000), blurRadius: 18, offset: Offset(0, 4)),
                  ],
                ),
                alignment: Alignment.center,
                child: full
                    ? ClipOval(
                        child: EntityPicture(kind: EntityKind.item, id: item, width: 58, height: 58, fit: BoxFit.contain),
                      )
                    : ItemGlyphIcon(glyph, size: 36, color: _Hud.text),
              ),
              const SizedBox(height: 5),
              Text(label.toUpperCase(),
                  textAlign: TextAlign.center, style: _Hud.label(color: lit ? _Hud.edge : _Hud.dim, size: 11.5)),
              Text(
                part?.spec.name ?? item ?? l10n.hangarEmptyPort,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: _Hud.name(color: full ? _Hud.text : _Hud.dim, size: 14),
              ),
              if (owned) Text(l10n.loadoutOwned, style: _Hud.label(color: _Hud.edge, size: 10)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Protection per area and what the loadout adds up to, on a strip along
/// the bottom of the stage.
class _StatStrip extends StatelessWidget {
  const _StatStrip({required this.stats});

  final GearStats? stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final s = stats;
    String pct(double? v) => v == null ? '0%' : '${formatMeasureNumber(v)}%';
    final cells = <(String, String, String?)>[
      for (final a in BodyArea.values)
        (
          switch (a) {
            BodyArea.head => l10n.loadoutAreaHead,
            BodyArea.torso => l10n.loadoutAreaTorso,
            BodyArea.arms => l10n.loadoutAreaArms,
            BodyArea.legs => l10n.loadoutAreaLegs,
          },
          pct(s?.protection[a]?.damage),
          '${l10n.loadoutStun} ${pct(s?.protection[a]?.stun)}',
        ),
      if (s?.temperature case final t?)
        (l10n.loadoutTemperature, '${formatMeasureNumber(t.min)}/${formatMeasureNumber(t.max)}°', null),
      if (s?.radiation case final r?) (l10n.loadoutRadiation, '${formatMeasureNumber(r.capacity)} REM', null),
      if (s?.gforce case final g?) ('G', '${g > 0 ? '+' : ''}${formatMeasureNumber(g)}%', null),
      if (s?.mass case final m?) (l10n.loadoutWeight, '${formatMeasureNumber(m)} kg', null),
      if (s?.carry case final c?) (l10n.loadoutPockets, '${formatMeasureNumber(c)} µSCU', null),
    ];
    return CustomPaint(
      painter: const _StripPainter(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
        child: Wrap(
          children: [
            for (final (label, value, sub) in cells)
              SizedBox(
                width: 109,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label.toUpperCase(),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: _Hud.label(size: 11)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(value, style: _Hud.number(size: 19)),
                      ),
                      if (sub != null) Text(sub, style: _Hud.label(size: 10).copyWith(letterSpacing: 0.4)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The strip's glass, its top-right corner cut, a green line along its top.
class _StripPainter extends CustomPainter {
  const _StripPainter();

  static const _cut = 18.0;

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
  bool shouldRepaint(_StripPainter old) => false;
}
