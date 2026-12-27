import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/chat_providers.dart';
import '../../providers/voice_providers.dart';
import '../../theme/ava_theme.dart';

/// What a reply of A.V.A's can do with her voice: Stop, with moving bars,
/// while it is being said; else Play, to hear it again. Nothing when there is
/// nothing to say, or no reply voice to say it with. [leading] and [trailing]
/// are drawn around it only when something is.
///
/// No [Tooltip]: it sits in scrolling lists (see the chat's note on the
/// Windows accessibility bridge).
class ReplyControl extends ConsumerWidget {
  const ReplyControl({
    super.key,
    required this.message,
    this.stopOnly = false,
    this.leading,
    this.trailing,
  });

  final ChatMessage message;

  /// No Play: only while it is being said (the dock's bubble).
  final bool stopOnly;

  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final line = spokenLineOf(message);
    if (line == null) return const SizedBox.shrink();
    // Null: not this one. Else whether its sound is out yet.
    final sounding = ref.watch(spokenReplyProvider
        .select((s) => s != null && identical(s.message, message) ? s.sounding : null));
    final speaking = sounding != null;
    if (!speaking &&
        (stopOnly ||
            !(ref.watch(ttsCapabilitiesProvider).value?.canSpeak(ref.watch(selectedVoiceProvider)) ?? false))) {
      return const SizedBox.shrink();
    }
    final l10n = AppL10n.of(context);
    final speaker = ref.read(confirmationSpeakerProvider);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ?leading,
        InkWell(
          customBorder: const CircleBorder(),
          mouseCursor: AvaTheme.clickable,
          onTap: () => unawaited(
              speaking ? speaker.stop() : speaker.speak(line, of: message)),
          child: Container(
            width: _kButton,
            height: _kButton,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AvaTheme.accent.withValues(alpha: 0.45)),
            ),
            child: Icon(
              speaking ? Icons.stop_rounded : Icons.play_arrow_rounded,
              size: 14,
              color: AvaTheme.accent,
              semanticLabel: speaking ? l10n.replyStop : l10n.replyPlay,
            ),
          ),
        ),
        if (speaking) ...[
          const SizedBox(width: 8),
          PlayingBars(moving: sounding),
        ],
        ?trailing,
      ],
    );
  }
}

const double _kButton = 22;

/// Four small bars that bounce while [moving], and rest low until then (the
/// voice is still being made) or with the system's reduced motion. The ticker
/// runs only while they bounce.
class PlayingBars extends StatefulWidget {
  const PlayingBars({super.key, required this.moving});

  final bool moving;

  @override
  State<PlayingBars> createState() => _PlayingBarsState();
}

class _PlayingBarsState extends State<PlayingBars> with SingleTickerProviderStateMixin {
  late final AnimationController _beat =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(PlayingBars old) {
    super.didUpdateWidget(old);
    _run();
  }

  bool get _bounces => widget.moving && !MediaQuery.disableAnimationsOf(context);

  void _run() {
    if (!_bounces) {
      _beat.stop();
    } else if (!_beat.isAnimating) {
      _beat.repeat();
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          size: const Size(14, 12),
          painter: _BarsPainter(_beat, moving: _bounces, color: AvaTheme.accent),
        ),
      );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.beat, {required this.moving, required this.color}) : super(repaint: beat);

  final Animation<double> beat;
  final bool moving;
  final Color color;

  /// Where in its beat each bar is, so they don't move as one.
  static const _phases = [0.0, 0.22, 0.5, 0.11];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = moving ? color : color.withValues(alpha: 0.6);
    for (final (i, phase) in _phases.indexed) {
      final share = moving ? 0.3 + 0.7 * (0.5 - 0.5 * math.cos(2 * math.pi * (beat.value + phase))) : 0.3;
      final height = size.height * share;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * 4.0, (size.height - height) / 2, 2, height),
          const Radius.circular(1),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => old.moving != moving || old.color != color;
}

/// Esc stops the reply being said, wherever the focus is. It doesn't take the
/// key: Esc still closes what it closes.
class EscapeStopsReply extends ConsumerStatefulWidget {
  const EscapeStopsReply({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<EscapeStopsReply> createState() => _EscapeStopsReplyState();
}

class _EscapeStopsReplyState extends ConsumerState<EscapeStopsReply> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        ref.read(spokenReplyProvider) != null) {
      unawaited(ref.read(confirmationSpeakerProvider).stop());
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
