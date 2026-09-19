import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/stt_model.dart';
import '../../../domain/entities/audio_input_device.dart';
import '../../../domain/entities/tts_voice.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/audio_providers.dart';
import '../../providers/listening_providers.dart';
import '../../providers/voice_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/ava_slider.dart';
import '../../widgets/settings_card.dart';
import 'mic_level_meter.dart';

/// Voice configuration (spec §5), one card per concern. A.V.A is English-only;
/// voice selection shows live availability (Edge needs network, Kokoro needs
/// local weights).
class VoiceSettingsView extends ConsumerWidget {
  const VoiceSettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
      children: const [
        _InputCard(),
        SizedBox(height: 14),
        _ProcessingCard(),
        SizedBox(height: 14),
        _InteractionCard(),
        SizedBox(height: 14),
        _ReplyVoiceCard(),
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
        SettingsDropdown<SttModel>(
          value: model,
          items: [
            for (final m in SttModel.values)
              DropdownMenuItem(value: m, child: Text(modelLabel(m))),
          ],
          onChanged: (m) {
            if (m != null) {
              ref.read(sttModelProvider.notifier).select(m);
            }
          },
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
            items: [
              for (final e in TtsEngine.values)
                DropdownMenuItem(value: e, child: Text(sourceLabel(e))),
            ],
            onChanged: (e) {
              if (e != null) {
                ref.read(speechSourceProvider.notifier).select(e);
              }
            },
          ),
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
          Row(
            children: [
              Text(
                l10n.settingsVoiceVolume.toUpperCase(),
                style: TextStyle(
                  color: AvaTheme.textDim,
                  fontSize: 10,
                  letterSpacing: 1.5,
                ),
              ),
              Expanded(
                child: AvaSlider(
                  value: volume.clamp(0.0, 1.0),
                  onChanged: (v) => ref.read(ttsVolumeProvider.notifier).set(v),
                ),
              ),
              SizedBox(
                width: 34,
                child: Text(
                  '${(volume * 100).round()}',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 11),
                ),
              ),
            ],
          ),
          const _VoiceTestRow(),
        ],
      ],
    );
  }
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
                  ? '${d.label}  •  ${l10n.settingsMicDefaultTag}'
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
            child: Row(
              children: [
                Expanded(
                  child: Text(o.voice.label, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 8),
                Text(
                  statusText(o.availability),
                  style: TextStyle(
                    color: statusColor(o.availability),
                    fontSize: 10,
                  ),
                ),
              ],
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
