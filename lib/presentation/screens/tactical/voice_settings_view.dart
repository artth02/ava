import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/entities/audio_input_device.dart';
import '../../../l10n/app_localizations.dart';
import '../../app.dart';
import '../../providers/audio_providers.dart';
import '../../theme/ava_theme.dart';

/// Voice / language configuration (spec §5). Language toggle + microphone
/// selection are live; TTS engine selection is stubbed until the TTS increment.
class VoiceSettingsView extends ConsumerWidget {
  const VoiceSettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final locale = ref.watch(localeProvider);
    final current =
        locale?.languageCode ?? Localizations.localeOf(context).languageCode;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _SectionLabel(l10n.settingsLanguage),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
            ButtonSegment(value: 'pt', label: Text(l10n.languagePortuguese)),
          ],
          selected: {current == 'pt' ? 'pt' : 'en'},
          onSelectionChanged: (s) =>
              ref.read(localeProvider.notifier).state = Locale(s.first),
        ),
        const SizedBox(height: 28),
        const _MicrophoneSection(),
        const SizedBox(height: 28),
        _SectionLabel(l10n.settingsTtsEngine),
        const SizedBox(height: 8),
        Text(l10n.settingsTtsStub,
            style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
      ],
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _SectionLabel(l10n.settingsMicrophone),
            const Spacer(),
            IconButton(
              tooltip: l10n.settingsMicRefresh,
              iconSize: 16,
              visualDensity: VisualDensity.compact,
              onPressed: notifier.refreshDevices,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (permission.valueOrNull == false)
          _PermissionRow(onGrant: notifier.grantPermission)
        else
          devices.when(
            loading: () => const _Loading(),
            error: (e, _) => Text('$e',
                style: TextStyle(color: AvaTheme.danger, fontSize: 12)),
            data: (list) => _DeviceDropdown(
              devices: list,
              selectedId: selected.valueOrNull?.id,
              onChanged: (id) => notifier.select(
                id == null
                    ? null
                    : list.firstWhere((d) => d.id == id),
              ),
            ),
          ),
      ],
    );
  }
}

class _DeviceDropdown extends StatelessWidget {
  const _DeviceDropdown({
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
    if (devices.isEmpty) {
      return Text(l10n.settingsMicNone,
          style: TextStyle(color: AvaTheme.textDim, fontSize: 12));
    }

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
              d.isDefault ? '${d.label}  •  ${l10n.settingsMicDefaultTag}' : d.label,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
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

class _Loading extends StatelessWidget {
  const _Loading();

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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text.toUpperCase(),
        style: TextStyle(
            color: AvaTheme.textDim, fontSize: 11, letterSpacing: 2));
  }
}
