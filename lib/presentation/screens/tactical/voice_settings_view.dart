import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/whisper_model.dart';
import '../../../domain/entities/assistant_language.dart';
import '../../../domain/entities/audio_input_device.dart';
import '../../../domain/entities/tts_voice.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/audio_providers.dart';
import '../../providers/listening_providers.dart';
import '../../providers/voice_providers.dart';
import '../../theme/ava_theme.dart';
import 'mic_level_meter.dart';

/// Voice / language configuration (spec §5).
///
/// UI display language and assistant (listen/speak) language are independent
/// settings. Voice selection is per assistant language and shows live
/// availability (Edge needs network, Kokoro needs local weights).
class VoiceSettingsView extends ConsumerWidget {
  const VoiceSettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: const [
        _UiLanguageSection(),
        SizedBox(height: 26),
        _AssistantLanguageSection(),
        SizedBox(height: 26),
        _MicrophoneSection(),
        SizedBox(height: 26),
        _VoiceSection(),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _UiLanguageSection extends ConsumerWidget {
  const _UiLanguageSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final locale = ref.watch(uiLocaleProvider);
    final code =
        locale?.languageCode ?? Localizations.localeOf(context).languageCode;

    return _Section(
      label: l10n.settingsUiLanguage,
      hint: l10n.settingsUiLanguageHint,
      child: SegmentedButton<String>(
        segments: [
          ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
          ButtonSegment(value: 'pt', label: Text(l10n.languagePortuguese)),
        ],
        selected: {code == 'pt' ? 'pt' : 'en'},
        onSelectionChanged: (s) =>
            ref.read(uiLocaleProvider.notifier).select(Locale(s.first)),
      ),
    );
  }
}

class _AssistantLanguageSection extends ConsumerWidget {
  const _AssistantLanguageSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final lang = ref.watch(assistantLanguageProvider);

    return _Section(
      label: l10n.settingsAssistantLanguage,
      hint: l10n.settingsAssistantLanguageHint,
      child: SegmentedButton<AssistantLanguage>(
        segments: [
          for (final l in AssistantLanguage.values)
            ButtonSegment(value: l, label: Text(l.nativeName)),
        ],
        selected: {lang},
        onSelectionChanged: (s) =>
            ref.read(assistantLanguageProvider.notifier).select(s.first),
      ),
    );
  }
}

class _MicrophoneSection extends ConsumerWidget {
  const _MicrophoneSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final permission = ref.watch(micPermissionProvider);
    final devices = ref.watch(inputDevicesProvider);
    final selected = ref.watch(selectedMicProvider);
    final notifier = ref.read(selectedMicProvider.notifier);

    final listening = ref.watch(continuousListeningProvider);
    final pipeline = ref.watch(voicePipelineProvider);

    return _Section(
      label: l10n.settingsMicrophone,
      action: _RefreshButton(
        tooltip: l10n.settingsMicRefresh,
        onPressed: notifier.refreshDevices,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (permission.valueOrNull == false)
            _PermissionRow(onGrant: notifier.grantPermission)
          else ...[
            devices.when(
              loading: _Spinner.new,
              error: (e, _) => _ErrorText('$e'),
              data: (list) => _MicDropdown(
                devices: list,
                selectedId: selected.valueOrNull?.id,
                onChanged: (id) => notifier.select(
                  id == null ? null : list.firstWhere((d) => d.id == id),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const MicLevelMeter(),
          ],
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: listening,
            onChanged: (v) =>
                ref.read(continuousListeningProvider.notifier).set(v),
            title: Text(l10n.settingsContinuousListening,
                style: const TextStyle(fontSize: 13)),
            subtitle: Text(l10n.settingsContinuousListeningHint,
                style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
          ),
          if (pipeline.blockedBy == VoiceBlock.engine)
            _ErrorText(l10n.settingsSttMissing, dim: true),
          if (pipeline.blockedBy == VoiceBlock.permission)
            _ErrorText(l10n.settingsMicPermissionNeeded, dim: true),
          const SizedBox(height: 14),
          const _SpeedSection(),
        ],
      ),
    );
  }
}

class _SpeedSection extends ConsumerWidget {
  const _SpeedSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final model = ref.watch(sttModelProvider);
    final hangover = ref.watch(sttHangoverProvider);

    String modelLabel(WhisperModelPref p) => switch (p) {
          WhisperModelPref.tiny => l10n.sttModelTiny,
          WhisperModelPref.base => l10n.sttModelBase,
          WhisperModelPref.small => l10n.sttModelSmall,
          WhisperModelPref.turbo => l10n.sttModelTurbo,
          WhisperModelPref.auto => l10n.sttModelAuto,
        };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.settingsSttModel.toUpperCase(),
            style: TextStyle(
                color: AvaTheme.textDim, fontSize: 10, letterSpacing: 1.5)),
        const SizedBox(height: 6),
        DropdownButtonFormField<WhisperModelPref>(
          initialValue: model,
          isExpanded: true,
          decoration: const InputDecoration(isDense: true),
          items: [
            for (final p in WhisperModelPref.values)
              DropdownMenuItem(value: p, child: Text(modelLabel(p))),
          ],
          onChanged: (p) {
            if (p != null) {
              ref.read(sttModelProvider.notifier).select(p);
            }
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(l10n.settingsSttDelay.toUpperCase(),
                style: TextStyle(
                    color: AvaTheme.textDim,
                    fontSize: 10,
                    letterSpacing: 1.5)),
            Expanded(
              child: Slider(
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
              child: Text('${hangover}ms',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
            ),
          ],
        ),
      ],
    );
  }
}

class _VoiceSection extends ConsumerWidget {
  const _VoiceSection();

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

    return _Section(
      label: l10n.settingsVoice,
      hint: l10n.settingsVoiceHint,
      action: _RefreshButton(
        tooltip: l10n.settingsVoiceRefresh,
        onPressed: () {
          ref.invalidate(ttsCapabilitiesProvider);
          ref.invalidate(voiceOptionsProvider);
        },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: spoken,
            onChanged: (v) =>
                ref.read(spokenRepliesProvider.notifier).set(v),
            title: Text(l10n.settingsSpokenReplies,
                style: const TextStyle(fontSize: 13)),
            subtitle: Text(l10n.settingsSpokenRepliesHint,
                style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
          ),
          if (!spoken)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(l10n.settingsSpokenRepliesOff,
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
            )
          else ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<TtsEngine>(
            initialValue: source,
            isExpanded: true,
            decoration: InputDecoration(
              isDense: true,
              labelText: l10n.settingsVoiceSource,
            ),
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
          const SizedBox(height: 12),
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
          const SizedBox(height: 16),
          Row(
            children: [
              Text(l10n.settingsVoiceVolume.toUpperCase(),
                  style: TextStyle(
                      color: AvaTheme.textDim,
                      fontSize: 10,
                      letterSpacing: 1.5)),
              Expanded(
                child: Slider(
                  value: volume.clamp(0.0, 1.0),
                  onChanged: (v) =>
                      ref.read(ttsVolumeProvider.notifier).set(v),
                ),
              ),
              SizedBox(
                width: 34,
                child: Text('${(volume * 100).round()}',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const _VoiceTestRow(),
          ],
        ],
      ),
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
        color: AvaTheme.surfaceHi,
        borderRadius: BorderRadius.circular(6),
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
            label: Text(l10n.voiceTest.toUpperCase(),
                style: const TextStyle(fontSize: 11)),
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

    return DropdownButtonFormField<String?>(
      initialValue: selectedId,
      isExpanded: true,
      decoration: const InputDecoration(isDense: true),
      items: [
        DropdownMenuItem(value: null, child: Text(l10n.settingsMicSystemDefault)),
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

    return DropdownButtonFormField<String>(
      initialValue: options.any((o) => o.voice.id == selectedId)
          ? selectedId
          : options.first.voice.id,
      isExpanded: true,
      decoration: const InputDecoration(isDense: true),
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
                      color: statusColor(o.availability), fontSize: 10),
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
          child: Text(l10n.settingsMicPermissionNeeded,
              style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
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

class _Section extends StatelessWidget {
  const _Section({
    required this.label,
    required this.child,
    this.hint,
    this.action,
  });

  final String label;
  final Widget child;
  final String? hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label.toUpperCase(),
                style: TextStyle(
                    color: AvaTheme.textDim, fontSize: 11, letterSpacing: 2)),
            const Spacer(),
            ?action,
          ],
        ),
        if (hint != null) ...[
          const SizedBox(height: 2),
          Text(hint!,
              style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
        ],
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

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
          child:
              CircularProgressIndicator(strokeWidth: 2, color: AvaTheme.accent),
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
