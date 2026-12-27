import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/persona_providers.dart';
import '../../../presentation/providers/voice_providers.dart';
import '../../../presentation/theme/ava_theme.dart';
import '../../../presentation/widgets/settings_card.dart';
import '../../../presentation/widgets/smooth_scroll.dart';
import '../../../presentation/widgets/soft_scroll_edges.dart';
import '../../domain/persona/persona_catalog.dart';
import '../../domain/telemetry/spoken_warnings.dart';

/// Game-configuration section for the persona: the switch (off by default),
/// which one, what it calls the pilot, and a few lines to hear.
class PersonaConfigView extends ConsumerStatefulWidget {
  const PersonaConfigView({super.key});

  @override
  ConsumerState<PersonaConfigView> createState() => _PersonaConfigViewState();
}

class _PersonaConfigViewState extends ConsumerState<PersonaConfigView> {
  final _name = TextEditingController();
  bool _nameLoaded = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// A few lines of the persona, one of each kind, as it would say them now.
  void _hear() {
    final persona = ref.read(personaProvider);
    if (persona == null) return;
    final lines = [
      persona.smallTalk('greeting'),
      persona.command('toggle_landing_gear', readBackKey: 'down'),
      persona.warning((
        key: WarningKey.hull,
        line: '',
        urgent: false,
        level: 1,
        tone: WarningTone.calm,
        args: const {'n': '40'},
      )),
    ].nonNulls;
    ref.read(confirmationSpeakerProvider).speak(lines.join(' '));
  }

  Future<void> _saveName() async {
    final text = _name.text.trim();
    if (text.isEmpty) return;
    await ref.read(personaAddressProvider.notifier).set(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final enabled = ref.watch(personaEnabledProvider);
    final id = ref.watch(personaIdProvider);
    final pack = ref.watch(personaPackProvider);
    final address = ref.watch(personaAddressProvider);
    final defaultAddress = pack.value?.address ?? '';
    final addressed = address == null || address.isNotEmpty;
    if (!_nameLoaded && pack.hasValue) {
      _name.text = address == null || address.isEmpty ? defaultAddress : address;
      _nameLoaded = true;
    }

    return SoftScrollEdges(
      child: SmoothScroll(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 6 + MediaQuery.paddingOf(context).top, 20, 20),
          child: SettingsCard(
            label: l10n.personaSectionLabel,
            children: [
              SettingsToggleRow(
                title: l10n.personaTitle,
                subtitle: l10n.personaSubtitle,
                value: enabled,
                onChanged: (on) => ref.read(personaEnabledProvider.notifier).set(on),
              ),
              if (enabled) ...[
                Divider(height: 1, color: Colors.white.withValues(alpha: 0.06)),
                Text(l10n.personaWhich,
                    style: TextStyle(color: AvaTheme.textDim, fontSize: 12, fontWeight: FontWeight.w600)),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final entry in kPersonaCatalog)
                      ChoiceChip(
                        label: Text(entry.label),
                        selected: entry.id == id,
                        onSelected: (_) => ref.read(personaIdProvider.notifier).set(entry.id),
                      ),
                  ],
                ),
                if (pack.value case final loaded?)
                  Text(loaded.summary, style: TextStyle(color: AvaTheme.textDim, fontSize: 13)),
                SettingsToggleRow(
                  title: l10n.personaAddressTitle,
                  subtitle: l10n.personaAddressSubtitle,
                  value: addressed,
                  onChanged: (on) =>
                      ref.read(personaAddressProvider.notifier).set(on ? null : ''),
                ),
                if (addressed)
                  Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _name,
                          onSubmitted: (_) => _saveName(),
                          decoration: InputDecoration(labelText: l10n.personaAddressName),
                        ),
                      ),
                      OutlinedButton(onPressed: _saveName, child: Text(l10n.personaAddressSave)),
                    ],
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: pack.hasValue ? _hear : null,
                    icon: const Icon(Icons.volume_up_outlined, size: 18),
                    label: Text(l10n.personaHear),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
