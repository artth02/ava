import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/hangar_providers.dart';
import '../../../presentation/providers/lore_providers.dart';
import '../../../presentation/theme/ava_theme.dart';
import '../../../presentation/widgets/settings_card.dart';
import '../../data/db/universe_db_locator.dart' show CorpusState;

/// Game-configuration Lore section: on/off toggle + corpus status. This is
/// Star-Citizen-specific (the placed universe corpus), so it lives in the
/// per-game Configuration dialog, not the app-level Settings dialog — the
/// LLM tier and reply-language pickers live in Voice settings instead (they
/// govern how A.V.A talks back, the same concern the Spoken Reply card
/// already covers).
class LoreConfigView extends ConsumerWidget {
  const LoreConfigView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final enabled = ref.watch(loreEnabledProvider);
    final corpusMeta = ref.watch(corpusMetaProvider);
    final outdated = ref.watch(corpusStateProvider).value == CorpusState.outdated;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
      child: SettingsCard(
        label: l10n.loreSectionLabel,
        children: [
          SettingsToggleRow(
            title: l10n.loreEnabledTitle,
            subtitle: l10n.loreEnabledSubtitle,
            value: enabled,
            onChanged: (on) => ref.read(loreEnabledProvider.notifier).set(on),
          ),
          SettingsToggleRow(
            title: l10n.loreShowPicturesTitle,
            subtitle: l10n.loreShowPicturesSubtitle,
            value: ref.watch(showPicturesProvider),
            onChanged: (on) => ref.read(showPicturesProvider.notifier).set(on),
          ),
          Text(
            outdated ? l10n.loreCorpusOutdated : corpusMeta.when(
              data: (meta) => meta == null
                  ? l10n.loreCorpusNotInstalled
                  : l10n.loreCorpusStatus(
                      meta['corpusVersion'] ?? '?',
                      meta['gameVersion'] ?? '?',
                      meta['chunkCount'] ?? '?',
                    ),
              loading: () => '…',
              error: (_, _) => l10n.loreCorpusNotInstalled,
            ),
            style: TextStyle(color: AvaTheme.textDim, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
