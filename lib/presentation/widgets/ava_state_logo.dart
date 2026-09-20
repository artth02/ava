import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/ava_state_provider.dart';
import '../theme/ava_theme.dart';
import 'ava_state_colors.dart';

/// The A.V.A wordmark, optionally with a [subtitle] (what the letters stand
/// for) beneath it. Both are set in the AVA face and take the current state
/// colour, easing between states over 350 ms. The animated voice bars are a
/// separate widget (`AvaVoiceBars`) so they can live elsewhere on screen.
///
/// Depends only on [avaVisualStateProvider] and app-wide providers — no
/// `Scaffold`, sidebar, or screen context — so this same widget can be
/// dropped into a future overlay window with no changes. The subtitle is passed
/// in rather than localized here for the same reason.
class AvaStateLogo extends ConsumerWidget {
  const AvaStateLogo({super.key, this.size = 28, this.subtitle});

  final double size;

  /// Line under the wordmark (drawn upper-case), or null for the wordmark alone.
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(avaVisualStateProvider);
    final outcome = state == AvaVisualState.executed
        ? avaOutcomeColorFor(ref.watch(lastCommandOutcomeProvider))
        : null;
    final target = avaStateColor(state, outcome);
    final line = subtitle;

    // Decorative text: excluded from semantics (see AvaVoiceBars).
    return ExcludeSemantics(
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: target),
        duration: const Duration(milliseconds: 350),
        builder: (context, animated, _) {
          final color = animated ?? target;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The AVA face draws "A" as a bar-less Λ; it is a single weight,
              // so no fontWeight (a synthesized bold would smear the strokes).
              Text(
                'AVA',
                style: TextStyle(
                  fontFamily: AvaTheme.logoFontFamily,
                  color: color,
                  fontSize: size * 0.95,
                  letterSpacing: size * 0.1,
                  height: 1.0,
                ),
              ),
              if (line != null) ...[
                SizedBox(height: size * 0.14),
                Text(
                  line.toUpperCase(),
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: AvaTheme.logoFontFamily,
                    color: color.withValues(alpha: 0.8),
                    fontSize: size * 0.3,
                    letterSpacing: size * 0.045,
                    height: 1.0,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
