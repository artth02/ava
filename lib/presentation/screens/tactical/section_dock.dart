import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/chat_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/ava_voice_bars.dart';

/// The main page's foot, a HUD rail floating over the section: a carousel of
/// circles on a thin glowing line. The open section is always the big circle
/// in the middle; the others sit beside it, smaller (the order wraps round,
/// so a click brings that section to the middle and the rest shift along).
/// A hovered circle names itself under it; the open one never does. The
/// Assistant is a ring of voice bars round a mic, with no border, reacting to
/// the voice whatever section is open.
///
/// It lies over the bottom of the section: what scrolls under it shows
/// through, blurred more toward the window's foot.
class SectionDock extends ConsumerWidget {
  const SectionDock({super.key});

  static const _order = [
    HomeSection.hangar,
    HomeSection.assistant,
    HomeSection.loadout,
    HomeSection.logs,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final section = ref.watch(homeSectionProvider);
    final open = _order.indexOf(section);

    String label(HomeSection s) => switch (s) {
          HomeSection.assistant => l10n.assistantSection,
          HomeSection.hangar => l10n.hangarTab,
          HomeSection.loadout => l10n.loadoutTab,
          HomeSection.logs => l10n.tacticalConsole,
        };

    return SizedBox(
      height: kDockHeight,
      child: LayoutBuilder(builder: (context, box) {
        final mid = box.maxWidth / 2;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            const Positioned.fill(child: _Backdrop()),
            // The rail, through the middle of the circles, fading at both ends.
            Positioned(
              left: 0,
              right: 0,
              top: kRailY,
              child: Center(
                child: Container(
                  width: _kRailWidth,
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AvaTheme.accent.withValues(alpha: 0),
                        AvaTheme.accent.withValues(alpha: 0.55),
                        AvaTheme.accent.withValues(alpha: 0.55),
                        AvaTheme.accent.withValues(alpha: 0),
                      ],
                      stops: const [0, 0.25, 0.75, 1],
                    ),
                    boxShadow: [
                      BoxShadow(
                          color: AvaTheme.accent.withValues(alpha: 0.3),
                          blurRadius: 10),
                    ],
                  ),
                ),
              ),
            ),
            for (var i = 0; i < _order.length; i++)
              _carouselItem(
                ref,
                section: _order[i],
                label: label(_order[i]),
                slot: carouselSlot(i, open, _order.length),
                mid: mid,
              ),
          ],
        );
      }),
    );
  }

  Widget _carouselItem(
    WidgetRef ref, {
    required HomeSection section,
    required String label,
    required int slot,
    required double mid,
  }) {
    final d = _kSlotSize[slot]!;
    return AnimatedPositioned(
      key: ValueKey('dock-${section.name}'),
      duration: _kMove,
      curve: _kCurve,
      left: mid + _kSlotX[slot]! - d / 2,
      top: kRailY - d / 2,
      width: d,
      height: d,
      child: _RailItem(
        section: section,
        label: label,
        selected: slot == 0,
        faded: slot == 2,
        onTap: () => ref.read(homeSectionProvider.notifier).state = section,
      ),
    );
  }
}

/// Where section [index] sits when [open] is the open one, of [count]: 0 is
/// the big circle (second from the left), -1/+1 beside it, +2 the far right
/// (the order wraps round).
int carouselSlot(int index, int open, int count) =>
    ((index - open + count + 1) % count) - 1;

/// The dock's full height: the open circle, and room under it for a hovered
/// neighbour's name.
const double kDockHeight = _kTop + _kOpen + 34;

/// The rail's height from the dock's top: through every circle's middle.
const double kRailY = _kTop + _kOpen / 2;

const double _kTop = 8;
const double _kOpen = 104; // the open section's circle
const Map<int, double> _kSlotSize = {-1: 56, 0: _kOpen, 1: 56, 2: 44};
const Map<int, double> _kSlotX = {-1: -108, 0: 0, 1: 108, 2: 196};
const double _kRailWidth = 780;
const Duration _kMove = Duration(milliseconds: 400);
const Curve _kCurve = Cubic(0.2, 0.8, 0.2, 1);

/// Behind the rail: what is under it shows through, blurred more and more
/// toward the foot (a gradient blur: thin bands, each a little stronger, so
/// no edge shows where the blur starts), under a light tint that keeps the
/// rail readable.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  // Blur per band, top to bottom: eases in from almost nothing.
  static const _sigmas = [0.3, 0.6, 1.0, 1.5, 2.1, 2.8, 3.6, 4.5, 5.5, 6.5];

  @override
  Widget build(BuildContext context) {
    final step = kDockHeight / _sigmas.length;
    return Stack(
      children: [
        for (var i = 0; i < _sigmas.length; i++)
          Positioned(
            left: 0,
            right: 0,
            top: i * step,
            height: step,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: _sigmas[i], sigmaY: _sigmas[i]),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AvaTheme.surface.withValues(alpha: 0),
                  AvaTheme.surface.withValues(alpha: 0.15),
                  AvaTheme.surface.withValues(alpha: 0.4),
                ],
                stops: const [0, 0.5, 1],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One circle of the carousel; it fills the size its slot gives it.
class _RailItem extends StatefulWidget {
  const _RailItem({
    required this.section,
    required this.label,
    required this.selected,
    required this.faded,
    required this.onTap,
  });

  final HomeSection section;
  final String label;
  final bool selected;

  /// The far slot: dimmed until hovered.
  final bool faded;
  final VoidCallback onTap;

  @override
  State<_RailItem> createState() => _RailItemState();
}

class _RailItemState extends State<_RailItem> {
  bool _hover = false;

  @override
  void didUpdateWidget(_RailItem old) {
    super.didUpdateWidget(old);
    // A click moves the circle away from under the pointer.
    if (widget.selected && !old.selected) _hover = false;
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final hovered = _hover && !selected;
    final assistant = widget.section == HomeSection.assistant;

    return Semantics(
      button: true,
      selected: selected,
      label: widget.label,
      child: MouseRegion(
        cursor: AvaTheme.clickable,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedOpacity(
            duration: _kMove,
            opacity: widget.faded && !hovered ? 0.55 : 1,
            child: AnimatedScale(
              duration: const Duration(milliseconds: 160),
              scale: hovered ? 1.08 : 1,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  if (assistant)
                    _AssistantFace(selected: selected)
                  else
                    _IconFace(
                      section: widget.section,
                      selected: selected,
                      hovered: hovered,
                    ),
                  // The name, under the circle, while hovered (never on the
                  // open one: the page already says where you are).
                  Positioned(
                    top: null,
                    bottom: -22,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 180),
                        opacity: hovered ? 1 : 0,
                        child: Text(
                          widget.label.toUpperCase(),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.visible,
                          style: TextStyle(
                            color: AvaTheme.text,
                            fontSize: 10.5,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w600,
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

/// Hangar, Loadout, Logs: an icon in a ring, accent and lit when open.
class _IconFace extends StatelessWidget {
  const _IconFace(
      {required this.section, required this.selected, required this.hovered});

  final HomeSection section;
  final bool selected;
  final bool hovered;

  @override
  Widget build(BuildContext context) {
    final icon = switch (section) {
      HomeSection.hangar => Icons.warehouse_outlined,
      HomeSection.loadout => Icons.accessibility_new_rounded,
      HomeSection.logs => Icons.terminal_rounded,
      HomeSection.assistant => throw StateError('the Assistant has its own face'),
    };
    final color = selected
        ? AvaTheme.accent
        : (hovered ? AvaTheme.text : AvaTheme.textDim);
    return LayoutBuilder(builder: (context, box) {
      final d = box.maxWidth;
      return AnimatedContainer(
        duration: _kMove,
        curve: _kCurve,
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AvaTheme.surface,
          border: Border.all(
            color: selected
                ? AvaTheme.accent
                : AvaTheme.textDim.withValues(alpha: hovered ? 0.8 : 0.45),
            width: selected ? 2 : 1.5,
          ),
          boxShadow: [
            // A gap of the page round the ring, so the rail stops short of it.
            BoxShadow(color: AvaTheme.surface, spreadRadius: selected ? 6 : 4),
            if (selected)
              BoxShadow(
                color: AvaTheme.accent.withValues(alpha: 0.35),
                blurRadius: 34,
              ),
          ],
        ),
        child: Icon(icon, size: d * 0.33, color: color),
      );
    });
  }
}

/// The Assistant: no ring of its own, just the voice bars round a mic; when
/// open, a light that starts at the bars and fades outward (the middle stays
/// unlit).
class _AssistantFace extends StatelessWidget {
  const _AssistantFace({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final d = box.maxWidth;
      return SizedBox.square(
        dimension: d,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // The page's colour behind it, so the rail doesn't run through.
            Container(
              width: d * 0.88,
              height: d * 0.88,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AvaTheme.surface),
            ),
            Positioned(
              left: -d * 0.3,
              top: -d * 0.3,
              width: d * 1.6,
              height: d * 1.6,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  duration: _kMove,
                  opacity: selected ? 1 : 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AvaTheme.accent.withValues(alpha: 0),
                          AvaTheme.accent.withValues(alpha: 0),
                          AvaTheme.accent.withValues(alpha: 0.13),
                          AvaTheme.accent.withValues(alpha: 0.05),
                          AvaTheme.accent.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.54, 0.62, 0.8, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Positioned.fill(child: AvaVoiceBars.ring()),
            Icon(Icons.mic_none_rounded,
                size: d * (selected ? 0.26 : 0.3), color: AvaTheme.accent),
          ],
        ),
      );
    });
  }
}
