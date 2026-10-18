import 'dart:async';

import 'package:flutter/widgets.dart';

import '../theme/ava_theme.dart';

/// A message this new or newer arrives with motion; an older one (scrolled
/// back into view, or there when the page opened) is drawn at rest.
const Duration kArrivalWindow = Duration(milliseconds: 1500);

/// How long A.V.A's three dots stand in for a reply before it shows.
const Duration kThinkingTime = Duration(milliseconds: 650);

const Duration _kSlide = Duration(milliseconds: 380);

/// [child] sliding up and fading in when [at] is just now ([kArrivalWindow]);
/// with [thinking], three pulsing dots stand in for it first
/// ([kThinkingTime]), as A.V.A "thinks". Everything stops once it has
/// arrived (an idle window draws no frames), and nothing moves when the
/// system asks for reduced motion.
class Arrival extends StatefulWidget {
  const Arrival({
    super.key,
    required this.at,
    required this.child,
    this.thinking = false,
    this.dotsAlignment = Alignment.centerLeft,
  });

  final DateTime at;
  final Widget child;
  final bool thinking;

  /// Where the dots sit while they stand in (A.V.A's side of the chat).
  final AlignmentGeometry dotsAlignment;

  @override
  State<Arrival> createState() => _ArrivalState();
}

class _ArrivalState extends State<Arrival> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: _kSlide);
  AnimationController? _dots;
  Timer? _wait;
  var _thinking = false;

  @override
  void initState() {
    super.initState();
    final still = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    final fresh = DateTime.now().difference(widget.at) < kArrivalWindow;
    if (!fresh || still) {
      _in.value = 1;
      return;
    }
    if (!widget.thinking) {
      _in.forward();
      return;
    }
    _thinking = true;
    _dots = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
    _wait = Timer(kThinkingTime, () {
      if (!mounted) return;
      _dots?.stop();
      setState(() => _thinking = false);
      _in.forward();
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _dots?.dispose();
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_thinking) {
      return Align(alignment: widget.dotsAlignment, child: ThinkingDots(animation: _dots!));
    }
    final curve = CurvedAnimation(parent: _in, curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: curve,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: curve.value,
        child: Transform.translate(offset: Offset(0, (1 - curve.value) * 14), child: child),
      ),
    );
  }
}

/// Three dots pulsing in turn, in a small balloon: A.V.A working on a reply.
class ThinkingDots extends StatelessWidget {
  const ThinkingDots({super.key, required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'A.V.A is replying',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AvaTheme.surfaceHi,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AvaTheme.textDim.withValues(alpha: 0.16)),
          ),
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 5),
                  _dot((animation.value - i * 0.18) % 1),
                ],
              ],
            ),
          ),
        ),
      );

  // Each dot brightens and lifts once per cycle, a beat after the one before.
  Widget _dot(double phase) {
    final lift = phase < 0.4 ? (phase < 0.2 ? phase / 0.2 : (0.4 - phase) / 0.2) : 0.0;
    return Transform.translate(
      offset: Offset(0, -3 * lift),
      child: Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.lerp(AvaTheme.textDim.withValues(alpha: 0.5), AvaTheme.accent, lift),
        ),
      ),
    );
  }
}
