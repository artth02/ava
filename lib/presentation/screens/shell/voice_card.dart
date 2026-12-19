import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/intent/fast_path_intent_parser.dart';
import '../../../domain/intent_engine.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/audio_providers.dart';
import '../../providers/listening_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/key_cap.dart';
import '../../widgets/mic_state.dart';
import '../settings/settings_dialog.dart';

/// Under this width the card is a lone button: the collapsed rail, and the
/// sidebar mid-way through collapsing or opening.
const double _kCardMinWidth = 150;

/// What stops A.V.A hearing the pilot, with the reason and the way out.
typedef _Problem = ({String reason, String action, VoidCallback fix});

/// The sidebar's voice card: what the mic is doing, a button that turns
/// listening on and off, and whether the rest is ready. Only what is wrong is
/// spelled out, with a button that does something about it.
class VoiceCard extends ConsumerWidget {
  const VoiceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);

    // Watched whatever the card shows: the pipeline lives as long as something
    // watches it.
    final pipeline = ref.watch(voicePipelineProvider);
    final listening = ref.watch(continuousListeningProvider);
    final permission = ref.watch(micPermissionProvider);
    final devices = ref.watch(inputDevicesProvider);
    final speech = ref.watch(speechReadyProvider);
    final engine = ref.watch(intentEngineProvider);
    final parser = ref.watch(intentParserProvider);

    void retryMic() {
      ref.invalidate(micPermissionProvider);
      ref.invalidate(inputDevicesProvider);
    }

    final _Problem? problem = permission.value == false
        ? (
            reason: l10n.voiceMicBlocked,
            action: l10n.voiceTryAgain,
            fix: retryMic
          )
        : devices.value?.isEmpty ?? false
            ? (
                reason: l10n.voiceNoMic,
                action: l10n.voiceTryAgain,
                fix: retryMic
              )
            : speech.value == false
                ? (
                    reason: l10n.voiceNoSpeechModel,
                    action: l10n.voiceFix,
                    fix: () => showSettingsDialog(context)
                  )
                : null;

    final checking = !permission.hasValue && permission.isLoading ||
        !devices.hasValue && devices.isLoading ||
        !speech.hasValue && speech.isLoading ||
        parser.isLoading && !parser.hasValue;

    // `keyword` is a deliberate choice, not a degradation — anything else
    // resolving to a bare FakeIntentParser means its real engine didn't load
    // (e.g. the embedding model isn't installed) and we fell back.
    final basicMatching = parser.hasValue &&
        engine != IntentEngine.keyword &&
        parser.value is! FastPathIntentParser;

    final mic = micStateOf(pipeline, l10n);
    void toggle() =>
        ref.read(continuousListeningProvider.notifier).set(!listening);
    final toggleLabel =
        listening ? l10n.voiceTurnOff : l10n.voiceTurnOn;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _kCardMinWidth) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Center(
              child: FittedBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (problem != null)
                      IconButton(
                        tooltip: '${l10n.voiceCantHear}: ${problem.reason}',
                        icon: Icon(Icons.warning_amber_rounded,
                            color: AvaTheme.warn),
                        onPressed: problem.fix,
                      )
                    else
                      _MicButton(
                        icon: mic.icon,
                        color: mic.color,
                        tooltip: '${mic.title} · $toggleLabel',
                        onPressed: toggle,
                      ),
                    if (problem == null && basicMatching)
                      IconButton(
                        tooltip: l10n.voiceBasicMatching,
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.info_outline,
                            size: 16, color: AvaTheme.warn),
                        onPressed: () => showSettingsDialog(context),
                      ),
                  ],
                ),
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AvaTheme.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: problem != null
                    ? AvaTheme.warn
                    : AvaTheme.fieldBorder,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: problem != null
                  ? _Trouble(title: l10n.voiceCantHear, problem: problem)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            _MicButton(
                              icon: mic.icon,
                              color: mic.color,
                              tooltip: toggleLabel,
                              onPressed: toggle,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(mic.title,
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 2),
                                  _Detail(state: pipeline, text: mic.detail),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Divider(height: 1),
                        ),
                        _Health(
                          checking: checking,
                          basicMatching: basicMatching,
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          side: BorderSide(color: color),
          shape: const CircleBorder(),
          fixedSize: const Size.square(36),
          minimumSize: const Size.square(36),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: Icon(icon, size: 18, color: color),
      );
}

/// The line under the mic's state, with the talk key drawn as a key.
class _Detail extends StatelessWidget {
  const _Detail({required this.state, required this.text});

  final VoicePipelineState state;
  final String text;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: AvaTheme.textDim, fontSize: 11);
    final key = state.talkKey;
    if (key == null || !text.contains(key.label)) {
      return Text(text, style: style);
    }
    // "Hold {key} to talk", cut where the key goes.
    final around = AppL10n.of(context).micHoldToTalk('\u0000').split('\u0000');
    return Wrap(
      spacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(around.first.trim(), style: style),
        // The keycap centres itself, so unbounded it would take the whole line.
        IntrinsicWidth(
            child: KeyCap(
                label: key.label, big: false, color: AvaTheme.textDim)),
        Text(around.last.trim(), style: style),
      ],
    );
  }
}

/// One line for everything behind the mic: ready, still being checked, or
/// understanding commands the basic way.
class _Health extends StatelessWidget {
  const _Health({required this.checking, required this.basicMatching});

  final bool checking;
  final bool basicMatching;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final (IconData icon, Color color, String text) = checking
        ? (Icons.more_horiz, AvaTheme.textDim, l10n.statusChecking)
        : basicMatching
            ? (Icons.info_outline, AvaTheme.warn, l10n.voiceBasicMatching)
            : (Icons.check_rounded, AvaTheme.ok, l10n.voiceAllReady);
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
        ),
        if (!checking && basicMatching)
          TextButton(
            onPressed: () => showSettingsDialog(context),
            style: TextButton.styleFrom(
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(l10n.voiceFix, style: const TextStyle(fontSize: 11)),
          ),
      ],
    );
  }
}

class _Trouble extends StatelessWidget {
  const _Trouble({required this.title, required this.problem});

  final String title;
  final _Problem problem;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 20, color: AvaTheme.warn),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(problem.reason,
                    style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: problem.fix,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child:
                      Text(problem.action, style: const TextStyle(fontSize: 11)),
                ),
              ],
            ),
          ),
        ],
      );
}
