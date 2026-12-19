import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/lore_providers.dart';
import '../../../presentation/theme/ava_theme.dart';
import '../../../presentation/widgets/settings_card.dart';
import '../../data/db/universe_db_locator.dart' show CorpusState;
import '../../data/lore/corpus_update.dart';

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
      padding: EdgeInsets.fromLTRB(
          20, 6 + MediaQuery.paddingOf(context).top, 20, 20),
      child: SettingsCard(
        label: l10n.loreSectionLabel,
        children: [
          SettingsToggleRow(
            title: l10n.loreEnabledTitle,
            subtitle: l10n.loreEnabledSubtitle,
            value: enabled,
            onChanged: (on) => ref.read(loreEnabledProvider.notifier).set(on),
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
          const _CorpusUpdateRow(),
        ],
      ),
    );
  }
}

/// "Check for updates": only runs when pressed (the app never checks on its
/// own), then offers the download, its progress and "Restore previous".
class _CorpusUpdateRow extends ConsumerWidget {
  const _CorpusUpdateRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final status = ref.watch(corpusUpdateProvider);
    final controller = ref.read(corpusUpdateProvider.notifier);
    final canRestore = ref.watch(corpusUpdaterProvider).value?.canRestore ?? false;
    final busy = status is CorpusUpdateChecking || status is CorpusUpdateDownloading;

    final message = switch (status) {
      CorpusUpdateIdle() => null,
      CorpusUpdateChecking() => l10n.loreUpdateChecking,
      CorpusUpdateChecked(:final result) => switch (result) {
          CorpusUpToDate(:final latest) => l10n.loreUpdateUpToDate(latest.gameVersion),
          CorpusUpdateAvailable(:final latest) =>
            l10n.loreUpdateAvailable(latest.gameVersion, (latest.bytes / 1e6).toStringAsFixed(0)),
          CorpusNeedsNewerApp(:final latest) => l10n.loreUpdateNeedsApp(latest.gameVersion),
          CorpusCheckFailed(:final reason) => l10n.loreUpdateFailed(reason),
        },
      CorpusUpdateDownloading(:final received, :final total) =>
        l10n.loreUpdateDownloading(total == 0 ? '0' : (received * 100 ~/ total).toString()),
      CorpusUpdateInstalled(:final restored, :final version) =>
        restored ? l10n.loreUpdateRestored : l10n.loreUpdateInstalled(version ?? '?'),
      CorpusUpdateFailed(:final reason) => l10n.loreUpdateFailed(reason),
    };
    final available = status is CorpusUpdateChecked && status.result is CorpusUpdateAvailable;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (status case CorpusUpdateDownloading(:final received, :final total))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: LinearProgressIndicator(value: total == 0 ? null : received / total),
          ),
        if (message != null)
          Text(message, style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
        Wrap(
          spacing: 8,
          children: [
            if (available)
              TextButton(onPressed: controller.install, child: Text(l10n.loreUpdateInstall))
            else
              TextButton(onPressed: busy ? null : controller.check, child: Text(l10n.loreUpdateCheck)),
            if (canRestore && !busy)
              TextButton(onPressed: controller.restorePrevious, child: Text(l10n.loreUpdateRestore)),
          ],
        ),
      ],
    );
  }
}
