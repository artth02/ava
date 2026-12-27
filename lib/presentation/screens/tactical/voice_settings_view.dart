import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/stt_model.dart';
import '../../../core/setup/artifact_manifest.dart' show kManifest;
import '../../../core/setup/dependency.dart' show DependencyId;
import '../../../core/setup/dependency_probe.dart' show sttDependency, ttsDependency;
import '../../../domain/entities/audio_input_device.dart';
import '../../../domain/entities/tts_voice.dart';
import '../../../domain/listen_mode.dart';
import '../../../domain/tts_voice_catalog.dart' show voiceById;
import '../../../domain/tts_voice_presets.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/audio_providers.dart';
import '../../providers/dependency_install_provider.dart';
import '../../providers/listening_providers.dart';
import '../../providers/voice_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/ava_slider.dart';
import '../../widgets/install_widgets.dart';
import '../../widgets/settings_card.dart';
import '../../widgets/smooth_scroll.dart';
import '../../widgets/soft_scroll_edges.dart';
import 'mic_level_meter.dart';
import 'talk_key_card.dart';

/// Voice configuration (spec §5), one card per concern. A.V.A is English-only;
/// the reply voice sits under "Spoken replies", shown only while it is on.
/// local weights).
class VoiceSettingsView extends ConsumerWidget {
  const VoiceSettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final intentModelMissing = (ref
                .watch(missingDependenciesProvider(DependencyId.embeddingModel))
                .value ??
            const [])
        .isNotEmpty;

    return SoftScrollEdges(
      child: SmoothScroll(child: ListView(
        padding: EdgeInsets.fromLTRB(
            20, 6 + MediaQuery.paddingOf(context).top, 20, 20),
        children: [
          const _InputCard(),
          const SizedBox(height: 14),
          const _ProcessingCard(),
          const SizedBox(height: 14),
          const _InteractionCard(),
          if (intentModelMissing) ...const [
            SizedBox(height: 14),
            _IntentCard(),
          ],
        ],
      )),
    );
  }
}

class _IntentCard extends ConsumerWidget {
  const _IntentCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final spec = kManifest[DependencyId.embeddingModel]!.spec;
    final install = ref.watch(
          installsProvider.select((m) => m[DependencyId.embeddingModel]),
        ) ??
        const InstallState.idle();

    return SettingsCard(
      label: l10n.settingsIntentModel,
      children: [
        Text(
          l10n.settingsIntentModelHint,
          style: TextStyle(color: AvaTheme.textDim, fontSize: 12),
        ),
        Row(
          children: [
            Expanded(
              child: Text(spec.title, style: const TextStyle(fontSize: 13)),
            ),
            if (install.isRunning)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              TextButton.icon(
                onPressed: () =>
                    ref.read(installsProvider.notifier).start(
                          DependencyId.embeddingModel,
                        ),
                icon: const Icon(Icons.download_rounded, size: 15),
                label: Text(l10n.installDownloadAction.toUpperCase()),
              ),
          ],
        ),
        const InstallProgressRow(ids: [DependencyId.embeddingModel]),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _InputCard extends ConsumerWidget {
  const _InputCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final permission = ref.watch(micPermissionProvider);
    final devices = ref.watch(inputDevicesProvider);
    final selected = ref.watch(selectedMicProvider);
    final notifier = ref.read(selectedMicProvider.notifier);
    final pipeline = ref.watch(voicePipelineProvider);

    return SettingsCard(
      label: l10n.settingsMicrophone,
      action: _RefreshButton(
        tooltip: l10n.settingsMicRefresh,
        onPressed: notifier.refreshDevices,
      ),
      children: [
        if (permission.value == false)
          _PermissionRow(onGrant: notifier.grantPermission)
        else ...[
          devices.when(
            loading: _Spinner.new,
            error: (e, _) => _ErrorText('$e'),
            data: (list) => _MicDropdown(
              devices: list,
              selectedId: selected.value?.id,
              onChanged: (id) => notifier.select(
                id == null ? null : list.firstWhere((d) => d.id == id),
              ),
            ),
          ),
          // A recessed well: the meter's idle bars are card-coloured, so they
          // need a slightly lighter backdrop to stay visible on the card.
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            decoration: BoxDecoration(
              color: AvaTheme.fieldOnCard,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const MicLevelMeter(),
          ),
        ],
        if (pipeline.blockedBy == VoiceBlock.permission)
          _ErrorText(l10n.settingsMicPermissionNeeded, dim: true),
      ],
    );
  }
}

class _ProcessingCard extends ConsumerWidget {
  const _ProcessingCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final model = ref.watch(sttModelProvider);
    final hangover = ref.watch(sttHangoverProvider);
    final pipeline = ref.watch(voicePipelineProvider);
    final selectedMissing = (ref
                .watch(missingDependenciesProvider(sttDependency(model)))
                .value ??
            const [])
        .isNotEmpty;

    String modelLabel(SttModel m) => switch (m) {
      SttModel.whisperFast => l10n.sttModelFast,
      SttModel.whisperStandard => l10n.sttModelStandard,
      SttModel.whisperAccurate => l10n.sttModelAccurate,
      SttModel.sherpaMoonshine => l10n.sttModelMoonshine,
      SttModel.sherpaTransducer => l10n.sttModelTransducer,
    };

    return SettingsCard(
      label: l10n.settingsSpeechProcessing,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsDropdown<SttModel>(
              value: model,
              // The closed field shows the plain name; the menu rows carry the
              // download button.
              selectedItemBuilder: (_) => [
                for (final m in SttModel.values)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(modelLabel(m), overflow: TextOverflow.ellipsis),
                  ),
              ],
              items: [
                for (final m in SttModel.values)
                  DropdownMenuItem(
                    value: m,
                    child: _SttMenuRow(model: m, label: modelLabel(m)),
                  ),
              ],
              onChanged: (m) {
                if (m != null) {
                  ref.read(sttModelProvider.notifier).select(m);
                }
              },
            ),
            _SttMissingNotice(model: model, label: modelLabel(model)),
            InstallProgressRow(ids: [
              for (final m in SttModel.values) sttDependency(m),
            ]),
          ],
        ),
        Row(
          children: [
            Text(
              l10n.settingsSttDelay.toUpperCase(),
              style: TextStyle(
                color: AvaTheme.textDim,
                fontSize: 10,
                letterSpacing: 1.5,
              ),
            ),
            Expanded(
              child: AvaSlider(
                value: hangover.toDouble().clamp(200, 1200),
                min: 200,
                max: 1200,
                divisions: 20,
                label: '${hangover}ms',
                onChanged: (v) =>
                    ref.read(sttHangoverProvider.notifier).set(v.round()),
              ),
            ),
            SizedBox(
              width: 52,
              child: Text(
                '${hangover}ms',
                textAlign: TextAlign.right,
                style: TextStyle(color: AvaTheme.textDim, fontSize: 11),
              ),
            ),
          ],
        ),
        // A missing model has its own notice (with the download) above.
        if (pipeline.blockedBy == VoiceBlock.engine && !selectedMissing)
          _ErrorText(l10n.settingsSttMissing, dim: true),
      ],
    );
  }
}

class _InteractionCard extends ConsumerWidget {
  const _InteractionCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final listening = ref.watch(continuousListeningProvider);
    final spoken = ref.watch(spokenRepliesProvider);
    final mode = ref.watch(listenModeProvider);

    return SettingsCard(
      label: l10n.settingsVoiceInteraction,
      divided: true,
      children: [
        SettingsToggleRow(
          title: l10n.settingsContinuousListening,
          subtitle: l10n.settingsContinuousListeningHint,
          value: listening,
          onChanged: (v) =>
              ref.read(continuousListeningProvider.notifier).set(v),
        ),
        if (listening && ref.watch(pushToTalkSupportedProvider))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ListenTiles(
                  mode: mode,
                  onPick: ref.read(listenModeProvider.notifier).set,
                ),
                if (mode == ListenMode.pushToTalk) ...const [
                  SizedBox(height: 10),
                  TalkKeyCard(),
                ],
              ],
            ),
          ),
        SettingsToggleRow(
          title: l10n.settingsSpokenReplies,
          subtitle: l10n.settingsSpokenRepliesHint,
          value: spoken,
          onChanged: (v) => ref.read(spokenRepliesProvider.notifier).set(v),
        ),
        // The voice belongs to spoken replies: it is only there while they are on.
        if (spoken) const _ReplyVoicePanel(),
        // Only where capture survives playback (Windows), and only matters
        // with both the mic and the voice on. With push to talk the key
        // already cuts a reply off.
        if (ref.watch(bargeInSupportedProvider) &&
            listening &&
            mode == ListenMode.alwaysOn &&
            spoken)
          SettingsToggleRow(
            title: l10n.settingsBargeIn,
            subtitle: l10n.settingsBargeInHint,
            value: ref.watch(bargeInProvider),
            onChanged: (v) => ref.read(bargeInProvider.notifier).set(v),
          ),
      ],
    );
  }
}

/// Style id for "the current settings match no preset".
const _customStyle = 'custom';

String _styleLabel(AppL10n l10n, String presetId) => switch (presetId) {
      'commanding' => l10n.voiceStyleCommanding,
      'velvet' => l10n.voiceStyleVelvet,
      'ironVelvet' => l10n.voiceStyleIronVelvet,
      _ => l10n.voiceStyleDefault,
    };

/// `−1.5 st` / `+2.0 st` / `0.0 st` — a pitch shift in semitones, with a proper
/// minus sign.
String _semitones(double v) {
  final abs = v.abs().toStringAsFixed(1);
  if (v.abs() < 0.05) return '$abs st';
  return '${v < 0 ? '−' : '+'}$abs st';
}

/// The reply voice under "Spoken replies", one card: the voice and how it is
/// set (accent, style, speed, pitch) with Hear and Change, then a Fine-tune
/// drawer, closed by default, holding the style tiles and the sliders. Most
/// pilots pick a voice once; the sliders stay out of the way until asked for.
class _ReplyVoicePanel extends ConsumerStatefulWidget {
  const _ReplyVoicePanel();

  @override
  ConsumerState<_ReplyVoicePanel> createState() => _ReplyVoicePanelState();
}

class _ReplyVoicePanelState extends ConsumerState<_ReplyVoicePanel> {
  bool _fineTune = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final selectedId = ref.watch(selectedVoiceProvider).id;
    final volume = ref.watch(ttsVolumeProvider);
    final speed = ref.watch(ttsSpeedProvider);
    final pitch = ref.watch(ttsPitchProvider);
    final styleId = presetFor(selectedId, speed, pitch)?.id ?? _customStyle;
    final style = styleId == _customStyle
        ? l10n.voiceStyleCustom
        : _styleLabel(l10n, styleId);
    // Either voice engine's download shows here, whichever voice is chosen:
    // a voice picked in the list may be downloaded without being selected.
    const voiceDependencies = [DependencyId.kokoroVoices, DependencyId.qwenVoice];
    final showsInstall = ref.watch(installsProvider.select((m) => voiceDependencies
        .any((d) => (m[d]?.status ?? InstallStatus.idle) != InstallStatus.idle)));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: AvaTheme.fieldOnCard,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _VoiceCard(
              summary:
                  '$style · ${speed.toStringAsFixed(2)}× · ${_semitones(pitch)}',
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, showsInstall ? 14 : 0),
              child: const InstallProgressRow(ids: voiceDependencies),
            ),
            Divider(height: 1, color: AvaTheme.textDim.withValues(alpha: 0.18)),
            _FineTuneHeader(
              open: _fineTune,
              onTap: () => setState(() => _fineTune = !_fineTune),
            ),
            if (_fineTune)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 18, // fixed: "Custom" must not push the tiles
                      child: Row(
                        children: [
                          Expanded(child: _Caption(l10n.settingsVoiceStyle)),
                          // Tuned away from every style: no tile is lit.
                          if (styleId == _customStyle)
                            Text(
                              l10n.voiceStyleCustom,
                              style: TextStyle(
                                  color: AvaTheme.textDim, fontSize: 12),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    _StyleTiles(selectedId: styleId, onPick: _applyStyle),
                    const SizedBox(height: 24),
                    _Caption(l10n.voiceAdjust),
                    const SizedBox(height: 6),
                    _SliderRow(
                      label: l10n.settingsVoiceVolume,
                      slider: AvaSlider(
                        value: volume.clamp(0.0, 1.0),
                        onChanged: (v) =>
                            ref.read(ttsVolumeProvider.notifier).set(v),
                      ),
                      readout: '${(volume * 100).round()}',
                    ),
                    _SliderRow(
                      label: l10n.settingsVoiceSpeed,
                      slider: AvaSlider(
                        value: speed.clamp(kTtsSpeedMin, kTtsSpeedMax),
                        min: kTtsSpeedMin,
                        max: kTtsSpeedMax,
                        divisions: 30, // steps of 0.05
                        label: '${speed.toStringAsFixed(2)}×',
                        onChanged: (v) =>
                            ref.read(ttsSpeedProvider.notifier).set(v),
                      ),
                      readout: '${speed.toStringAsFixed(2)}×',
                    ),
                    _SliderRow(
                      label: l10n.settingsVoicePitch,
                      slider: AvaSlider(
                        value: pitch.clamp(kTtsPitchMin, kTtsPitchMax),
                        min: kTtsPitchMin,
                        max: kTtsPitchMax,
                        divisions: 12, // steps of 0.5 semitone
                        label: _semitones(pitch),
                        onChanged: (v) =>
                            ref.read(ttsPitchProvider.notifier).set(v),
                      ),
                      readout: _semitones(pitch),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// A style sets voice, pace and pitch at once.
  Future<void> _applyStyle(VoicePreset preset) async {
    final voice = voiceById(preset.voiceId);
    if (voice == null) {
      throw StateError('style ${preset.id} names no voice: ${preset.voiceId}');
    }
    await ref.read(selectedVoiceProvider.notifier).select(voice);
    await ref.read(ttsSpeedProvider.notifier).set(preset.speed);
    await ref.read(ttsPitchProvider.notifier).set(preset.pitch);
  }
}

/// A small heading inside the drawer.
class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: TextStyle(
            color: AvaTheme.textDim, fontSize: 10, letterSpacing: 1.5),
      );
}

/// The ready-made styles side by side (two by two when narrow), each naming
/// the voice it switches to. None is lit when [selectedId] is no preset.
class _StyleTiles extends StatelessWidget {
  const _StyleTiles({required this.selectedId, required this.onPick});

  static const _gap = 10.0;
  static const _minTileWidth = 130.0;

  final String selectedId;
  final ValueChanged<VoicePreset> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final count = kVoicePresets.length;
          final oneRow = constraints.maxWidth >=
              count * _minTileWidth + (count - 1) * _gap;
          final columns = oneRow ? count : 2;
          final width =
              (constraints.maxWidth - (columns - 1) * _gap) / columns;
          return Wrap(
            spacing: _gap,
            runSpacing: _gap,
            children: [
              for (final p in kVoicePresets)
                SizedBox(
                  // A hair under, so rounding never wraps the row.
                  width: width - 0.01,
                  child: _StyleTile(
                    preset: p,
                    selected: p.id == selectedId,
                    onTap: () => onPick(p),
                  ),
                ),
            ],
          );
        },
      );
}

class _StyleTile extends StatelessWidget {
  const _StyleTile({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final VoicePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _ChoiceTile(
        selected: selected,
        onTap: onTap,
        child: _TileText(
          title: _styleLabel(AppL10n.of(context), preset.id),
          subtitle: voiceById(preset.voiceId)?.label ?? preset.voiceId,
        ),
      );
}

/// Push to talk | Always on.
class _ListenTiles extends StatelessWidget {
  const _ListenTiles({required this.mode, required this.onPick});

  final ListenMode mode;
  final ValueChanged<ListenMode> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    Widget tile(ListenMode m, IconData icon, String title, String subtitle) =>
        Expanded(
          child: _ChoiceTile(
            selected: m == mode,
            onTap: () => onPick(m),
            child: Row(
              children: [
                Icon(icon,
                    size: 20,
                    color: m == mode ? AvaTheme.accent : AvaTheme.textDim),
                const SizedBox(width: 12),
                Expanded(child: _TileText(title: title, subtitle: subtitle)),
              ],
            ),
          ),
        );
    return Row(
      children: [
        tile(ListenMode.pushToTalk, Icons.keyboard_outlined,
            l10n.listenPushToTalk, l10n.listenPushToTalkHint),
        const SizedBox(width: 8),
        tile(ListenMode.alwaysOn, Icons.mic_none, l10n.listenAlwaysOn,
            l10n.listenAlwaysOnHint),
      ],
    );
  }
}

class _TileText extends StatelessWidget {
  const _TileText({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AvaTheme.textDim, fontSize: 11),
          ),
        ],
      );
}

/// One of a few choices side by side, the picked one lit.
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? Color.alphaBlend(
                AvaTheme.accent.withValues(alpha: 0.14), AvaTheme.surfaceHi)
            : AvaTheme.surfaceHi,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
              color: selected ? AvaTheme.accent : AvaTheme.fieldBorder),
        ),
        child: InkWell(
          mouseCursor: AvaTheme.clickable,
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// `⚙ Fine-tune volume, speed and pitch ˅`: opens and closes the drawer.
class _FineTuneHeader extends StatelessWidget {
  const _FineTuneHeader({required this.open, required this.onTap});

  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.tune, size: 15, color: AvaTheme.textDim),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppL10n.of(context).voiceFineTune,
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 12),
                ),
              ),
              AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration: const Duration(milliseconds: 150),
                child: Icon(Icons.expand_more,
                    size: 18, color: AvaTheme.textDim),
              ),
            ],
          ),
        ),
      );
}

/// The chosen voice: a mark, its name over its accent and [summary], then
/// Hear (or Download, while its model is not here) and Change (the voice
/// list). While Hear plays, the line under the name is what is being said.
class _VoiceCard extends ConsumerStatefulWidget {
  const _VoiceCard({required this.summary});

  final String summary;

  @override
  ConsumerState<_VoiceCard> createState() => _VoiceCardState();
}

class _VoiceCardState extends ConsumerState<_VoiceCard> {
  bool _busy = false;

  Future<void> _play(String phrase) async {
    setState(() => _busy = true);
    try {
      await ref.read(confirmationSpeakerProvider).speak(phrase);
    } finally {
      if (mounted) {
        // Advance only after playback ends, so the next Hear says a new line.
        ref.read(ttsTestPhraseProvider.notifier).roll();
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final voice = ref.watch(selectedVoiceProvider);
    final options = ref.watch(voiceOptionsProvider).value ?? const [];
    final phrase = ref.watch(ttsTestPhraseProvider);
    final ready = options
        .where((o) => o.voice.id == voice.id)
        .every((o) => o.availability == VoiceAvailability.ready);
    final voiceDependency = ttsDependency(voice);
    final installing = ref.watch(installsProvider
            .select((m) => m[voiceDependency]?.isRunning)) ??
        false;
    final parts = voice.label.split(' · ');
    final name = parts.first;
    final accent = parts.skip(1).join(' · ');

    final dim = TextStyle(color: AvaTheme.textDim, fontSize: 12);
    final small = const TextStyle(fontSize: 11);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AvaTheme.accent.withValues(alpha: 0.14),
            ),
            child: Icon(Icons.graphic_eq, size: 20, color: AvaTheme.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 2),
                Text(
                  _busy
                      ? '“$phrase”'
                      : [
                          if (accent.isNotEmpty) accent,
                          if (ready) widget.summary else l10n.voiceNeedsModel,
                        ].join(' · '),
                  style: _busy ? dim.copyWith(fontStyle: FontStyle.italic) : dim,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (ready)
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _play(phrase),
              icon: _busy
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.play_arrow_rounded, size: 16),
              label: Text(l10n.voiceHear.toUpperCase(), style: small),
            )
          else if (!installing)
            OutlinedButton.icon(
              onPressed: () => ref
                  .read(installsProvider.notifier)
                  .start(voiceDependency),
              icon: const Icon(Icons.download_rounded, size: 15),
              label: Text(l10n.installDownloadAction.toUpperCase(),
                  style: small),
            ),
          const SizedBox(width: 6),
          _ChangeVoiceButton(selectedId: voice.id),
        ],
      ),
    );
  }
}

/// CHANGE: the voice list, each with its availability (and a download button
/// in front while the model is missing). Opening it re-checks what's installed.
class _ChangeVoiceButton extends ConsumerWidget {
  const _ChangeVoiceButton({required this.selectedId});

  final String selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final options = ref.watch(voiceOptionsProvider).value ?? const [];

    String status(VoiceAvailability a) => switch (a) {
          VoiceAvailability.ready => l10n.voiceReady,
          VoiceAvailability.needsModel => l10n.voiceNeedsModel,
        };
    Color statusColor(VoiceAvailability a) => switch (a) {
          VoiceAvailability.ready => AvaTheme.ok,
          VoiceAvailability.needsModel => AvaTheme.textDim,
        };

    Future<void> open() async {
      ref.invalidate(ttsCapabilitiesProvider);
      ref.invalidate(voiceOptionsProvider);
      final button = context.findRenderObject()! as RenderBox;
      final overlay =
          Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
      final under = button.localToGlobal(Offset(0, button.size.height),
              ancestor: overlay) &
          button.size;
      final id = await showMenu<String>(
        context: context,
        position: RelativeRect.fromRect(under, Offset.zero & overlay.size),
        initialValue: selectedId,
        items: [
          for (final o in options)
            PopupMenuItem(
              value: o.voice.id,
              child: SizedBox(
                width: 260,
                child: _VoiceMenuRow(
                  option: o,
                  status: status(o.availability),
                  statusColor: statusColor(o.availability),
                ),
              ),
            ),
        ],
      );
      if (id == null || !context.mounted) return;
      ref
          .read(selectedVoiceProvider.notifier)
          .select(options.firstWhere((o) => o.voice.id == id).voice);
    }

    return Tooltip(
      message: l10n.settingsVoice,
      // A real button, not a PopupMenuButton: that wraps its child in an
      // InkWell of its own, a square behind the rounded outline.
      child: OutlinedButton(
        onPressed: options.isEmpty ? null : open,
        child: Text(l10n.voiceChange.toUpperCase(),
            style: const TextStyle(fontSize: 11)),
      ),
    );
  }
}

/// `LABEL ——o—— readout`: a settings slider with its caption and current value.
class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.slider,
    required this.readout,
  });

  final String label;
  final Widget slider;
  final String readout;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            SizedBox(
              width: 72, // same for every row, so the sliders line up
              child: Text(label, style: const TextStyle(fontSize: 13)),
            ),
            Expanded(child: slider),
            SizedBox(
              width: 60,
              child: Text(
                readout,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------

class _MicDropdown extends StatelessWidget {
  const _MicDropdown({
    required this.devices,
    required this.selectedId,
    required this.onChanged,
  });

  final List<AudioInputDevice> devices;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    if (devices.isEmpty) return _ErrorText(l10n.settingsMicNone, dim: true);

    return SettingsDropdown<String?>(
      value: selectedId,
      items: [
        DropdownMenuItem(
          value: null,
          child: Text(l10n.settingsMicSystemDefault),
        ),
        for (final d in devices)
          DropdownMenuItem(
            value: d.id,
            child: Text(
              d.isDefault
                  ? '${d.label} · ${l10n.settingsMicDefaultTag}'
                  : d.label,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// One voice in the Change list: its name and availability. A Kokoro voice
/// whose model is not on disk gets a download button in front.
class _VoiceMenuRow extends StatelessWidget {
  const _VoiceMenuRow({
    required this.option,
    required this.status,
    required this.statusColor,
  });

  final VoiceOption option;
  final String status;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        InstallLeading(
          id: ttsDependency(option.voice),
          show:
              option.availability == VoiceAvailability.needsModel,
        ),
        Expanded(
          child: Text(option.voice.label, overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: 8),
        Text(status, style: TextStyle(color: statusColor, fontSize: 10)),
      ],
    );
  }
}

/// One speech model in the open dropdown: its name, and — when its files (or the
/// whisper.cpp program it runs on) are not here yet — a download button in front
/// and "not downloaded" behind.
class _SttMenuRow extends ConsumerWidget {
  const _SttMenuRow({required this.model, required this.label});

  final SttModel model;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final id = sttDependency(model);
    final missing =
        (ref.watch(missingDependenciesProvider(id)).value ?? const []).isNotEmpty;

    return Row(
      children: [
        InstallLeading(id: id, show: missing),
        Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
        if (missing) ...[
          const SizedBox(width: 8),
          Text(
            l10n.voiceNeedsModel,
            style: TextStyle(color: AvaTheme.textDim, fontSize: 10),
          ),
        ],
      ],
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({required this.onGrant});

  final Future<void> Function() onGrant;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Row(
      children: [
        Icon(Icons.mic_off, size: 16, color: AvaTheme.warn),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            l10n.settingsMicPermissionNeeded,
            style: TextStyle(color: AvaTheme.textDim, fontSize: 12),
          ),
        ),
        TextButton(
          onPressed: () => onGrant(),
          child: Text(l10n.settingsMicGrant.toUpperCase()),
        ),
      ],
    );
  }
}

// ---- shared bits ----------------------------------------------------------

class _RefreshButton extends StatelessWidget {
  const _RefreshButton({required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    iconSize: 16,
    visualDensity: VisualDensity.compact,
    onPressed: onPressed,
    icon: const Icon(Icons.refresh),
  );
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(strokeWidth: 2, color: AvaTheme.accent),
    ),
  );
}

/// Under the speech-model dropdown, while the chosen model (or the program it
/// runs on) is not on this machine: says so, with the download size and a
/// DOWNLOAD button, so the closed dropdown doesn't hide why voice is off.
/// Nothing while it downloads (the progress row takes over) or once installed.
class _SttMissingNotice extends ConsumerWidget {
  const _SttMissingNotice({required this.model, required this.label});

  final SttModel model;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = sttDependency(model);
    final missing =
        ref.watch(missingDependenciesProvider(id)).value ?? const [];
    final status = ref.watch(installsProvider.select((m) => m[id]?.status));
    final running = status != null && status != InstallStatus.idle;
    if (missing.isEmpty || running) return const SizedBox.shrink();

    final l10n = AppL10n.of(context);
    final bytes = missing.fold<int>(
        0, (sum, d) => sum + kManifest[d]!.spec.downloadBytes);
    return Container(
      key: const ValueKey('stt-missing-notice'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: AvaTheme.warn.withValues(alpha: 0.10),
        border: Border.all(color: AvaTheme.warn.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, size: 18, color: AvaTheme.warn),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.settingsSttModelMissing(label, formatMegabytes(bytes)),
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: () => ref.read(installsProvider.notifier).start(id),
            icon: const Icon(Icons.download_rounded, size: 16),
            label: Text(l10n.installDownloadAction.toUpperCase(),
                style: const TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text, {this.dim = false});

  final String text;
  final bool dim;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: dim ? AvaTheme.textDim : AvaTheme.danger,
      fontSize: 12,
    ),
  );
}
