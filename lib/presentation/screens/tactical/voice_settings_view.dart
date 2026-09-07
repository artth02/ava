import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../app.dart';
import '../../theme/ava_theme.dart';

/// Voice / language configuration (spec §5). TTS engine selection is stubbed
/// until the TTS increment; the language toggle is live.
class VoiceSettingsView extends ConsumerWidget {
  const VoiceSettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final locale = ref.watch(localeProvider);
    final current = locale?.languageCode ??
        Localizations.localeOf(context).languageCode;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _SectionLabel(l10n.tacticalSettings),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
            ButtonSegment(value: 'pt', label: Text(l10n.languagePortuguese)),
          ],
          selected: {current == 'pt' ? 'pt' : 'en'},
          onSelectionChanged: (s) => ref
              .read(localeProvider.notifier)
              .state = Locale(s.first),
        ),
        const SizedBox(height: 24),
        _SectionLabel('TTS ENGINE'),
        const SizedBox(height: 8),
        Text('edge-tts / Kokoro-TTS — configured in a later build',
            style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
      ],
    );
  }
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
