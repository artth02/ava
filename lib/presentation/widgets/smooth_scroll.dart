import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

/// How long a mouse-wheel notch takes to glide to its place.
const Duration kWheelGlide = Duration(milliseconds: 220);

/// A wheel event shorter than this moves the list at once: a high-resolution
/// wheel sends many small ones, already smooth, that a glide would only delay.
const double kMinGlideDelta = 20;

/// Room a list leaves on its right for the scrollbar, when what it holds
/// would otherwise reach under it.
const double kScrollbarGutter = 16;

/// Gives the vertical list in [child] a [SmoothScrollController], so the mouse
/// wheel glides instead of jumping a notch per frame. The list must have no
/// controller of its own (one that does uses [SmoothScrollController]), and
/// each list needs its own [SmoothScroll].
class SmoothScroll extends StatefulWidget {
  const SmoothScroll({super.key, required this.child});

  final Widget child;

  @override
  State<SmoothScroll> createState() => _SmoothScrollState();
}

class _SmoothScrollState extends State<SmoothScroll> {
  final _controller = SmoothScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PrimaryScrollController(
        controller: _controller,
        automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
        child: widget.child,
      );
}

/// A [ScrollController] whose lists glide to where the mouse wheel sends them;
/// notches in quick succession add up. Dragging the scrollbar, a touchpad and
/// [jumpTo] stay direct.
class SmoothScrollController extends ScrollController {
  SmoothScrollController({super.debugLabel});

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) =>
      _SmoothScrollPosition(
        physics: physics,
        context: context,
        initialPixels: initialScrollOffset,
        keepScrollOffset: keepScrollOffset,
        oldPosition: oldPosition,
        debugLabel: debugLabel,
      );
}

class _SmoothScrollPosition extends ScrollPositionWithSingleContext {
  _SmoothScrollPosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  _GlideActivity? _glide;

  @override
  void pointerScroll(double delta) {
    final at = context.notificationContext;
    final still =
        at != null && (MediaQuery.maybeDisableAnimationsOf(at) ?? false);
    if (still || delta.abs() < kMinGlideDelta) {
      super.pointerScroll(delta);
      return;
    }

    final running = _glide;
    final from =
        running != null && identical(activity, running) ? running.target : pixels;
    final target = clampDouble(from + delta, minScrollExtent, maxScrollExtent);
    if (target == pixels) {
      goIdle();
      return;
    }
    final glide = _GlideActivity(
      this,
      from: pixels,
      target: target,
      vsync: context.vsync,
    );
    _glide = glide;
    beginActivity(glide);
    updateUserScrollDirection(
        target > pixels ? ScrollDirection.reverse : ScrollDirection.forward);
  }
}

class _GlideActivity extends DrivenScrollActivity {
  _GlideActivity(
    super.delegate, {
    required super.from,
    required this.target,
    required super.vsync,
  }) : super(to: target, duration: kWheelGlide, curve: Curves.easeOutCubic);

  final double target;

  /// What is under the pointer stays hoverable and clickable on the way, as
  /// it was when the wheel jumped.
  @override
  bool get shouldIgnorePointer => false;
}
