import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/stt_model.dart';
import '../../../core/llm/llama_paths.dart';
import '../../../core/setup/artifact_manifest.dart' show kManifest;
import '../../../core/setup/dependency.dart' show DependencyId;
import '../../../core/setup/dependency_probe.dart' show sttDependency;
import '../../../domain/entities/audio_input_device.dart';
import '../../../domain/entities/tts_voice.dart';
import '../../../domain/reply_language.dart';
import '../../../domain/tts_voice_catalog.dart' show voiceById;
import '../../../domain/tts_voice_presets.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/audio_providers.dart';
import '../../providers/dependency_install_provider.dart';
import '../../providers/listening_providers.dart';
import '../../providers/lore_providers.dart';
import '../../providers/voice_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/ava_slider.dart';
import '../../widgets/install_widgets.dart';
import '../../widgets/settings_card.dart';
import 'mic_level_meter.dart';

/// Voice configuration (spec §5), one card per concern. A.V.A is English-only;
/// voice selection shows live availability (Edge needs network, Kokoro needs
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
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
        const SizedBox(height: 14),
        const _ReplyVoiceCard(),
        if (ref.watch(loreEnabledProvider)) ...const [
          SizedBox(height: 14),
          _LoreModelCard(),
          SizedBox(height: 14),
          _LoreReplyLanguageCard(),
        ],
      ],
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
        if (pipeline.blockedBy == VoiceBlock.engine)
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
        SettingsToggleRow(
          title: l10n.settingsSpokenReplies,
          subtitle: l10n.settingsSpokenRepliesHint,
          value: spoken,
          onChanged: (v) => ref.read(spokenRepliesProvider.notifier).set(v),
        ),
      ],
    );
  }
}

/// Dropdown key for "the current settings match no preset".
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

class _ReplyVoiceCard extends ConsumerWidget {
  const _ReplyVoiceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final spoken = ref.watch(spokenRepliesProvider);
    final source = ref.watch(speechSourceProvider);
    final options = ref.watch(voiceOptionsProvider);
    final selectedId = ref.watch(selectedVoiceProvider).id;
    final volume = ref.watch(ttsVolumeProvider);
    final speed = ref.watch(ttsSpeedProvider);
    final pitch = ref.watch(ttsPitchProvider);
    // Unknown (still probing) counts as installed: no button flashes in.
    final kokoroInstalled =
        ref.watch(ttsCapabilitiesProvider).value?.kokoroModel ?? true;

    String sourceLabel(TtsEngine e) => switch (e) {
      TtsEngine.edge => l10n.voiceSourceEdge,
      TtsEngine.kokoro => l10n.voiceSourceKokoro,
      TtsEngine.system => l10n.voiceSourceSystem,
    };

    return SettingsCard(
      label: l10n.settingsVoice,
      action: _RefreshButton(
        tooltip: l10n.settingsVoiceRefresh,
        onPressed: () {
          ref.invalidate(ttsCapabilitiesProvider);
          ref.invalidate(voiceOptionsProvider);
        },
      ),
      children: [
        if (!spoken)
          Text(
            l10n.settingsSpokenRepliesOff,
            style: TextStyle(color: AvaTheme.textDim, fontSize: 12),
          )
        else ...[
          SettingsDropdown<TtsEngine>(
            value: source,
            label: l10n.settingsVoiceSource,
            selectedItemBuilder: (_) => [
              for (final e in TtsEngine.values)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(sourceLabel(e), overflow: TextOverflow.ellipsis),
                ),
            ],
            items: [
              for (final e in TtsEngine.values)
                DropdownMenuItem(
                  value: e,
                  child: Row(
                    children: [
                      // Kokoro needs its voices downloaded before it can speak.
                      InstallLeading(
                        id: DependencyId.kokoroVoices,
                        show: e == TtsEngine.kokoro && !kokoroInstalled,
                      ),
                      Expanded(
                        child: Text(sourceLabel(e),
                            overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ),
            ],
            onChanged: (e) {
              if (e != null) {
                ref.read(speechSourceProvider.notifier).select(e);
              }
            },
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              options.when(
                loading: _Spinner.new,
                error: (e, _) => _ErrorText('$e'),
                data: (list) => _VoiceDropdown(
                  options: list,
                  selectedId: selectedId,
                  onChanged: (voice) =>
                      ref.read(selectedVoiceProvider.notifier).select(voice),
                ),
              ),
              const InstallProgressRow(ids: [DependencyId.kokoroVoices]),
            ],
          ),
          // Only Kokoro can be tuned: a preset sets voice, pace and pitch at once.
          if (source == TtsEngine.kokoro)
            SettingsDropdown<String>(
              // The field keeps its own value once built, so it is rebuilt
              // whenever the voice / pace / pitch move it to another style (or to
              // "Custom") from outside — e.g. the Speed slider.
              key: ValueKey(presetFor(selectedId, speed, pitch)?.id ?? _customStyle),
              value: presetFor(selectedId, speed, pitch)?.id ?? _customStyle,
              label: l10n.settingsVoiceStyle,
              items: [
                for (final p in kVoicePresets)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text(_styleLabel(l10n, p.id)),
                  ),
                DropdownMenuItem(
                  value: _customStyle,
                  child: Text(l10n.voiceStyleCustom),
                ),
              ],
              onChanged: (id) async {
                // "Custom" is a description of the current settings, not a
                // choice: there is nothing to apply.
                final preset = kVoicePresets.where((p) => p.id == id).firstOrNull;
                final voice = preset == null ? null : voiceById(preset.voiceId);
                if (preset == null || voice == null) return;
                await ref.read(selectedVoiceProvider.notifier).select(voice);
                await ref.read(ttsSpeedProvider.notifier).set(preset.speed);
                await ref.read(ttsPitchProvider.notifier).set(preset.pitch);
              },
            ),
          _SliderRow(
            label: l10n.settingsVoiceVolume,
            slider: AvaSlider(
              value: volume.clamp(0.0, 1.0),
              onChanged: (v) => ref.read(ttsVolumeProvider.notifier).set(v),
            ),
            readout: '${(volume * 100).round()}',
          ),
          // Only Kokoro can change its pace; the other engines would ignore it.
          if (source == TtsEngine.kokoro)
            _SliderRow(
              label: l10n.settingsVoiceSpeed,
              slider: AvaSlider(
                value: speed.clamp(kTtsSpeedMin, kTtsSpeedMax),
                min: kTtsSpeedMin,
                max: kTtsSpeedMax,
                divisions: 30, // steps of 0.05
                label: '${speed.toStringAsFixed(2)}×',
                onChanged: (v) => ref.read(ttsSpeedProvider.notifier).set(v),
              ),
              readout: '${speed.toStringAsFixed(2)}×',
            ),
          if (source == TtsEngine.kokoro)
            _SliderRow(
              label: l10n.settingsVoicePitch,
              slider: AvaSlider(
                value: pitch.clamp(kTtsPitchMin, kTtsPitchMax),
                min: kTtsPitchMin,
                max: kTtsPitchMax,
                divisions: 12, // steps of 0.5 semitone
                label: _semitones(pitch),
                onChanged: (v) => ref.read(ttsPitchProvider.notifier).set(v),
              ),
              readout: _semitones(pitch),
            ),
          const _VoiceTestRow(),
        ],
      ],
    );
  }
}

/// The lore LLM tier (fast/quality) — shown only while lore is on, next to
/// the Spoken Reply card rather than as its own settings surface.
class _LoreModelCard extends ConsumerWidget {
  const _LoreModelCard();

  DependencyId _depFor(LoreModel m) =>
      m == LoreModel.fast ? DependencyId.loreModelFast : DependencyId.loreModelQuality;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final selected = ref.watch(loreModelProvider);
    final fastMissing =
        (ref.watch(missingDependenciesProvider(DependencyId.loreModelFast)).value ??
                const [])
            .isNotEmpty;
    final qualityMissing = (ref
                .watch(missingDependenciesProvider(DependencyId.loreModelQuality))
                .value ??
            const [])
        .isNotEmpty;
    final status = ref.watch(llmStatusProvider);

    return SettingsCard(
      label: l10n.loreModelSectionLabel,
      children: [
        Text(l10n.loreModelHint, style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
        SettingsDropdown<LoreModel>(
          value: selected,
          onChanged: (m) {
            if (m != null) ref.read(loreModelProvider.notifier).set(m);
          },
          selectedItemBuilder: (context) => [
            for (final m in LoreModel.values)
              Text(m == LoreModel.fast ? l10n.loreModelFast : l10n.loreModelQuality),
          ],
          items: [
            for (final m in LoreModel.values)
              DropdownMenuItem(
                value: m,
                child: Row(
                  children: [
                    InstallLeading(
                      id: _depFor(m),
                      show: m == LoreModel.fast ? fastMissing : qualityMissing,
                    ),
                    Expanded(
                      child: Text(m == LoreModel.fast ? l10n.loreModelFast : l10n.loreModelQuality),
                    ),
                  ],
                ),
              ),
          ],
        ),
        InstallProgressRow(ids: const [DependencyId.loreModelFast, DependencyId.loreModelQuality]),
        Text(
          status.when(
            data: (s) => switch (s) {
              LlmStatus.ready => l10n.loreLlmStatusReady,
              LlmStatus.starting => l10n.loreLlmStatusStarting,
              LlmStatus.idle => l10n.loreLlmStatusIdle,
              LlmStatus.failed => l10n.loreLlmStatusFailed,
              LlmStatus.notInstalled => l10n.loreLlmStatusNotInstalled,
            },
            loading: () => '…',
            error: (_, _) => l10n.loreLlmStatusFailed,
          ),
          style: TextStyle(color: AvaTheme.textDim, fontSize: 12),
        ),
      ],
    );
  }
}

/// The lore reply language — shown only while lore is on. Independent of the
/// Spoken Reply voice on purpose: TTS voices are English-only (both accents
/// above), while lore replies span 11 languages.
class _LoreReplyLanguageCard extends ConsumerWidget {
  const _LoreReplyLanguageCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final selected = ref.watch(replyLanguageProvider);

    return SettingsCard(
      label: l10n.loreReplyLanguageLabel,
      children: [
        Text(l10n.loreReplyLanguageHint,
            style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
        SettingsDropdown<String>(
          value: selected,
          onChanged: (tag) {
            if (tag != null) ref.read(replyLanguageProvider.notifier).set(tag);
          },
          items: [
            for (final l in kReplyLanguages)
              DropdownMenuItem(value: l.tag, child: Text('${l.name} (${l.tag})')),
          ],
        ),
      ],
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
  Widget build(BuildContext context) => Row(
        children: [
          SizedBox(
            width: 58, // same for every row, so the sliders line up
            child: Text(
              label.toUpperCase(),
              style: TextStyle(
                color: AvaTheme.textDim,
                fontSize: 10,
                letterSpacing: 1.5,
              ),
            ),
          ),
          Expanded(child: slider),
          SizedBox(
            width: 42,
            child: Text(
              readout,
              textAlign: TextAlign.right,
              style: TextStyle(color: AvaTheme.textDim, fontSize: 11),
            ),
          ),
        ],
      );
}

class _VoiceTestRow extends ConsumerStatefulWidget {
  const _VoiceTestRow();

  @override
  ConsumerState<_VoiceTestRow> createState() => _VoiceTestRowState();
}

class _VoiceTestRowState extends ConsumerState<_VoiceTestRow> {
  bool _busy = false;

  Future<void> _play(String phrase) async {
    setState(() => _busy = true);
    try {
      await ref.read(confirmationSpeakerProvider).speak(phrase);
    } finally {
      if (mounted) {
        // Advance only after playback ends, so the visible line is always the
        // one that was just read.
        ref.read(ttsTestPhraseProvider.notifier).roll();
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final phrase = ref.watch(ttsTestPhraseProvider);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: AvaTheme.fieldOnCard,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              phrase,
              style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _play(phrase),
            icon: _busy
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.volume_up, size: 15),
            label: Text(
              l10n.voiceTest.toUpperCase(),
              style: const TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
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

class _VoiceDropdown extends StatelessWidget {
  const _VoiceDropdown({
    required this.options,
    required this.selectedId,
    required this.onChanged,
  });

  final List<VoiceOption> options;
  final String? selectedId;
  final ValueChanged<TtsVoice> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);

    String statusText(VoiceAvailability a) => switch (a) {
      VoiceAvailability.ready => l10n.voiceReady,
      VoiceAvailability.needsNetwork => l10n.voiceNeedsNetwork,
      VoiceAvailability.needsModel => l10n.voiceNeedsModel,
      VoiceAvailability.unsupported => l10n.voiceUnsupported,
    };
    Color statusColor(VoiceAvailability a) => switch (a) {
      VoiceAvailability.ready => AvaTheme.ok,
      VoiceAvailability.needsNetwork => AvaTheme.warn,
      VoiceAvailability.needsModel => AvaTheme.textDim,
      VoiceAvailability.unsupported => AvaTheme.textDim,
    };

    if (options.isEmpty) {
      return _ErrorText(l10n.settingsMicNone, dim: true);
    }

    return SettingsDropdown<String>(
      value: options.any((o) => o.voice.id == selectedId)
          ? selectedId
          : options.first.voice.id,
      selectedItemBuilder: (_) => [
        for (final o in options)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(o.voice.label, overflow: TextOverflow.ellipsis),
          ),
      ],
      items: [
        for (final o in options)
          DropdownMenuItem(
            value: o.voice.id,
            child: _VoiceMenuRow(
              option: o,
              status: statusText(o.availability),
              statusColor: statusColor(o.availability),
            ),
          ),
      ],
      onChanged: (id) {
        if (id == null) return;
        onChanged(options.firstWhere((o) => o.voice.id == id).voice);
      },
    );
  }
}

/// One voice in the open dropdown: its name and availability. A Kokoro voice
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
          id: DependencyId.kokoroVoices,
          show: option.voice.engine == TtsEngine.kokoro &&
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
