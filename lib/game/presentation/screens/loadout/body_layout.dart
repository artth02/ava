/// A loadout the way Star Citizen's inventory shows it: the body in the
/// middle, its armor slots on the left with a line to the part each covers,
/// the backpack and the weapons (each with its attachment slots) on the
/// right, and what's carried on the belt below. Every slot opens the picker.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/loadout_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../domain/loadout/loadout.dart';
import '../../../domain/loadout/personal_loadout.dart';
import '../../../domain/lore/lore_entities.dart';
import '../../../domain/profile/hangar_catalog.dart';
import '../hangar/hangar_widgets.dart';
import 'body_figure.dart';
import 'loadout_view.dart';

/// Below this width the body layout is too small to read: the list shows.
const double kBodyLayoutMinWidth = 640;

// The canvas, in its own coordinates (scaled down to fit as a whole).
const double _armorWidth = 230;
const Offset _figureAt = Offset(310, 20);
const Size _canvas = Size(540, 500);
const double _tile = 64;
const double _smallTile = 44;

/// Each armor slot's tile top (a tile is [_tile] tall, centred on its
/// part's anchor), top to bottom.
final Map<BodySlot, double> _armorTop = {
  for (final area in BodyArea.values)
    area.piece: _figureAt.dy + kBodyAnchors[area]!.dy - _tile / 2,
  BodySlot.undersuit: 420,
};

/// The parts a tile lights on the figure while hovered.
Set<BodyArea> _areasOf(BodySlot slot) => switch (slot) {
      BodySlot.helmet => {BodyArea.head},
      BodySlot.core || BodySlot.backpack => {BodyArea.torso},
      BodySlot.arms => {BodyArea.arms},
      BodySlot.legs => {BodyArea.legs},
      BodySlot.undersuit => BodyArea.values.toSet(),
    };

class BodyLayout extends ConsumerStatefulWidget {
  const BodyLayout({super.key, required this.view, required this.owned});

  final GearView view;

  /// Items in the pilot's inventory (tagged OWNED).
  final Set<String> owned;

  @override
  ConsumerState<BodyLayout> createState() => _BodyLayoutState();
}

class _BodyLayoutState extends ConsumerState<BodyLayout> {
  /// Lit by a hovered tile.
  Set<BodyArea> _tileHover = const {};

  /// The figure's part under the pointer.
  BodyArea? _figureHover;

  LoadoutSlot? _slotAt(String path) => widget.view.slots.where((s) => s.port.path == path).firstOrNull;

  void _pick(LoadoutSlot slot) => pickGear(context, ref, widget.view, slot, widget.owned);

  Widget _tileFor(LoadoutSlot slot, {bool small = false, Set<BodyArea> lights = const {}}) {
    final l10n = AppL10n.of(context);
    return GearTile(
      slot: slot,
      label: gearSlotLabel(l10n, slot.port),
      part: widget.view.parts[slot.itemId],
      owned: slot.itemId != null && widget.owned.contains(slot.itemId),
      small: small,
      onTap: () => _pick(slot),
      onHover: lights.isEmpty ? null : (on) => setState(() => _tileHover = on ? lights : const {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final v = widget.view;
    final stats = ref.watch(gearStatsProvider(v.loadout.id)).value;
    final protection = {
      for (final MapEntry(key: area, value: p) in (stats?.protection ?? const {}).entries) area: p.damage,
    };
    final lit = {..._tileHover, ?_figureHover};
    final backpack = _slotAt(BodySlot.backpack.path);

    final canvas = SizedBox.fromSize(
      size: _canvas,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _ConnectorPainter(
                filled: {
                  for (final area in BodyArea.values)
                    area: _slotAt(area.piece.path)?.itemId != null,
                },
                lit: lit,
                accent: AvaTheme.accent,
                idle: AvaTheme.textDim.withValues(alpha: 0.35),
              ),
            ),
          ),
          Positioned(
            left: _figureAt.dx,
            top: _figureAt.dy,
            child: MouseRegion(
              cursor: _figureHover == null ? MouseCursor.defer : AvaTheme.clickable,
              onHover: (e) {
                final area = bodyAreaAt(e.localPosition);
                if (area != _figureHover) setState(() => _figureHover = area);
              },
              onExit: (_) => setState(() => _figureHover = null),
              child: GestureDetector(
                onTapUp: (d) {
                  final area = bodyAreaAt(d.localPosition);
                  final slot = area == null ? null : _slotAt(area.piece.path);
                  if (slot != null) _pick(slot);
                },
                child: CustomPaint(
                  size: kBodyFigureSize,
                  painter: BodyFigurePainter(
                    protection: protection,
                    backpack: backpack?.itemId != null,
                    highlight: lit,
                    base: AvaTheme.surfaceHi,
                    accent: AvaTheme.accent,
                    outline: AvaTheme.textDim.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
          ),
          for (final MapEntry(key: body, value: top) in _armorTop.entries)
            if (_slotAt(body.path) case final slot?)
              Positioned(left: 0, top: top, child: _tileFor(slot, lights: _areasOf(body))),
        ],
      ),
    );

    final weapons = [
      for (final s in v.slots)
        if (s.category == GearGroup.weapons.name && s.depth == 0) s,
    ];
    final right = SizedBox(
      width: 280,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (backpack != null) ...[
            const SizedBox(height: 20),
            _tileFor(backpack, lights: _areasOf(BodySlot.backpack)),
          ],
          if (weapons.isNotEmpty) ...[
            const SizedBox(height: 22),
            _Heading(l10n.loadoutGroupWeapons),
          ],
          for (final w in weapons) ...[
            const SizedBox(height: 8),
            _tileFor(w),
            if (_attachmentsOf(w) case final a when a.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 20, top: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final s in a) _tileFor(s, small: true)],
                ),
              ),
          ],
        ],
      ),
    );

    final belt = [
      for (final g in const [GearGroup.utility, GearGroup.throwables, GearGroup.consumables, GearGroup.magazines])
        if (v.slots.any((s) => s.category == g.name))
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _Heading(gearGroupLabel(l10n, g)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in v.slots.where((s) => s.category == g.name)) _tileFor(s, small: true),
                ],
              ),
            ],
          ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [canvas, const SizedBox(width: 24), right],
            ),
          ),
        ),
        if (belt.isNotEmpty) ...[
          const SizedBox(height: 20),
          Wrap(spacing: 28, runSpacing: 16, children: belt),
        ],
      ],
    );
  }

  /// A weapon's attachment slots (its magazine included), in order.
  List<LoadoutSlot> _attachmentsOf(LoadoutSlot weapon) => [
        for (final s in widget.view.slots)
          if (s.depth == 1 && s.port.path.startsWith('${weapon.port.path}/')) s,
      ];
}

/// One slot: its item's picture or type icon (a "+" when empty), what the
/// slot is, what's in it. A [small] tile (an attachment, the belt) shows the
/// slot name only; its item is in the picture.
class GearTile extends StatelessWidget {
  const GearTile({
    super.key,
    required this.slot,
    required this.label,
    this.part,
    this.owned = false,
    this.small = false,
    required this.onTap,
    this.onHover,
  });

  final LoadoutSlot slot;
  final String label;
  final PartOption? part;
  final bool owned;
  final bool small;
  final VoidCallback onTap;
  final void Function(bool)? onHover;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final item = slot.itemId;
    final size = small ? _smallTile : _tile;
    final box = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AvaTheme.surfaceHi,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: item == null ? AvaTheme.dividerLow : AvaTheme.accent.withValues(alpha: 0.7),
          width: item == null ? 1 : 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: item == null
          ? Icon(Icons.add, size: small ? 16 : 20, color: AvaTheme.textDim)
          : EntityPicture(
              kind: EntityKind.item,
              id: item,
              width: size - 6,
              height: size - 6,
              fit: BoxFit.contain,
            ),
    );
    final body = small
        ? SizedBox(
            width: 64,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                box,
                const SizedBox(height: 3),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AvaTheme.textDim, fontSize: 10.5)),
              ],
            ),
          )
        : SizedBox(
            width: _armorWidth,
            child: Row(
              children: [
                box,
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label.toUpperCase(),
                          style: TextStyle(color: AvaTheme.textDim, fontSize: 10.5, letterSpacing: 1)),
                      Text(
                        part?.spec.name ?? item ?? l10n.hangarEmptyPort,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: item == null ? AvaTheme.textDim : null,
                        ),
                      ),
                      if (owned || part?.headline != null)
                        Text(
                          [if (owned) l10n.loadoutOwned, ?part?.headline].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: AvaTheme.textDim, fontSize: 11),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
    return MouseRegion(
      onEnter: onHover == null ? null : (_) => onHover!(true),
      onExit: onHover == null ? null : (_) => onHover!(false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: AvaTheme.clickable,
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: body,
        ),
      ),
    );
  }
}

/// A line from each armor tile to the part of the body it covers.
class _ConnectorPainter extends CustomPainter {
  _ConnectorPainter({required this.filled, required this.lit, required this.accent, required this.idle});

  final Map<BodyArea, bool> filled;
  final Set<BodyArea> lit;
  final Color accent;
  final Color idle;

  @override
  void paint(Canvas canvas, Size size) {
    for (final area in BodyArea.values) {
      final end = _figureAt + kBodyAnchors[area]!;
      final start = Offset(_armorWidth, end.dy);
      final on = lit.contains(area);
      final color = on ? accent : (filled[area] ?? false) ? accent.withValues(alpha: 0.45) : idle;
      final paint = Paint()
        ..color = color
        ..strokeWidth = on ? 1.6 : 1.1;
      canvas.drawLine(start, end, paint);
      canvas.drawCircle(end, on ? 3.5 : 2.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_ConnectorPainter old) =>
      old.accent != accent ||
      old.idle != idle ||
      old.lit.length != lit.length ||
      !old.lit.containsAll(lit) ||
      BodyArea.values.any((a) => old.filled[a] != filled[a]);
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      style: TextStyle(color: AvaTheme.textDim, fontSize: 11, letterSpacing: 1.5));
}
