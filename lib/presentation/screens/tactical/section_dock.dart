import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/chat_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/ava_voice_bars.dart';

/// The main page's foot, a HUD rail floating over the section: Assistant ·
/// Hangar · Loadout · Logs sit centred on a thin glowing line. The open
/// section is a ringed circle with its name under it; the others are bare
/// icons on the line, and a hovered one grows into a grey circle with its
/// name until clicked. The Assistant is the voice bars, so A.V.A's
/// listening is in view whatever section is open.
///
/// It lies over the bottom of the section: what scrolls under it shows
/// through, blurred more toward the window's foot.
class SectionDock extends ConsumerWidget {
  const SectionDock({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final section = ref.watch(homeSectionProvider);
    void go(HomeSection s) => ref.read(homeSectionProvider.notifier).state = s;

    Widget item(HomeSection s, String label, Widget glyph, {bool bars = false}) =>
        _RailItem(
          label: label,
          selected: section == s,
          onTap: () => go(s),
          bars: bars,
          glyph: glyph,
        );

    Widget icon(IconData data) => Icon(data, size: 22);

    return SizedBox(
      height: kDockHeight,
      child: Stack(
        children: [
          const Positioned.fill(child: _Backdrop()),
          // The rail, through the middle of the items, fading at both ends.
          Positioned(
            left: 0,
            right: 0,
            top: _kTop + _kCircle / 2,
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
                        color: AvaTheme.accent.withValues(alpha: 0.3), blurRadius: 10),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            top: _kTop,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                item(
                  HomeSection.assistant,
                  l10n.assistantSection,
                  const AvaVoiceBars.compact(size: 30),
                  bars: true,
                ),
                item(HomeSection.hangar, l10n.hangarTab,
                    icon(Icons.warehouse_outlined)),
                item(HomeSection.loadout, l10n.loadoutTab,
                    icon(Icons.accessibility_new_rounded)),
                item(HomeSection.logs, l10n.tacticalConsole,
                    icon(Icons.terminal_rounded)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The dock's full height.
const double kDockHeight = _kTop + _kCircle + _kLabelGap + _kLabelHeight + 12;

const double _kTop = 6;
const double _kCircle = 76; // the open section's circle
const double _kHoverCircle = 66;
const double _kLabelGap = 8;
const double _kLabelHeight = 14;
const double _kItemWidth = 136;
const double _kRailWidth = 780;
const Duration _kMorph = Duration(milliseconds: 240);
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

enum _Look { resting, hovered, selected }

/// One section on the rail: a bare glyph on the line, a grey circle while
/// hovered, the ringed circle (and its name) when open.
class _RailItem extends StatefulWidget {
  const _RailItem({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.glyph,
    required this.bars,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget glyph;

  /// The glyph is the voice bars: drawn at full size, shrunk when not open.
  final bool bars;

  @override
  State<_RailItem> createState() => _RailItemState();
}

class _RailItemState extends State<_RailItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final look = widget.selected
        ? _Look.selected
        : (_hover ? _Look.hovered : _Look.resting);
    final round = look != _Look.resting;
    final selected = look == _Look.selected;
    final color = selected ? AvaTheme.accent : AvaTheme.textDim;
    final circle = switch (look) {
      _Look.selected => _kCircle,
      _Look.hovered => _kHoverCircle,
      _Look.resting => 0.0,
    };

    return Semantics(
      selected: selected,
      button: true,
      child: MouseRegion(
        cursor: AvaTheme.clickable,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: SizedBox(
            width: _kItemWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: _kCircle,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedContainer(
                        duration: _kMorph,
                        curve: _kCurve,
                        width: circle,
                        height: circle,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AvaTheme.surface,
                          border: Border.all(
                            color: selected
                                ? AvaTheme.accent
                                : AvaTheme.textDim.withValues(alpha: round ? 0.5 : 0),
                            width: selected ? 2 : 1.5,
                          ),
                          boxShadow: [
                            if (selected)
                              BoxShadow(
                                color: AvaTheme.accent.withValues(alpha: 0.35),
                                blurRadius: 28,
                                spreadRadius: 5,
                              ),
                          ],
                        ),
                      ),
                      AnimatedScale(
                        duration: _kMorph,
                        curve: _kCurve,
                        // The glyph grows with the circle.
                        scale: switch (look) {
                          _Look.selected => widget.bars ? 1.0 : 1.2,
                          _Look.hovered => widget.bars ? 0.87 : 1.1,
                          _Look.resting => widget.bars ? 0.6 : 1.0,
                        },
                        child: IconTheme.merge(
                          data: IconThemeData(color: color),
                          child: widget.glyph,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: _kLabelGap),
                AnimatedOpacity(
                  duration: _kMorph,
                  opacity: round ? 1 : 0,
                  child: SizedBox(
                    height: _kLabelHeight,
                    child: Text(
                      widget.label.toUpperCase(),
                      style: TextStyle(
                        color: color,
                        fontSize: 10.5,
                        letterSpacing: 1.4,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
