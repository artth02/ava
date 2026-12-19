import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/lore_providers.dart';
import '../../../presentation/theme/ava_theme.dart';
import '../../../presentation/widgets/settings_card.dart';
import '../../../presentation/widgets/smooth_scroll.dart';
import '../../../presentation/widgets/soft_scroll_edges.dart';
import '../../data/db/universe_db_locator.dart' show CorpusState;
import '../../data/lore/corpus_update.dart';

/// Game-configuration Lore section: on/off toggle, questions to try, and the
/// game data with its updates. This is Star-Citizen-specific (the placed
/// universe corpus), so it lives in the per-game Configuration dialog, not the
/// app-level Settings dialog.
class LoreConfigView extends ConsumerWidget {
  const LoreConfigView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final enabled = ref.watch(loreEnabledProvider);

    return SoftScrollEdges(
      child: SmoothScroll(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              20, 6 + MediaQuery.paddingOf(context).top, 20, 20),
          child: SettingsCard(
            label: l10n.loreSectionLabel,
            children: [
              SettingsToggleRow(
                title: l10n.loreEnabledTitle,
                subtitle: l10n.loreEnabledSubtitle,
                value: enabled,
                onChanged: (on) =>
                    ref.read(loreEnabledProvider.notifier).set(on),
              ),
              _Examples(
                label: l10n.loreTryAsking,
                questions: [
                  l10n.loreExampleMine,
                  l10n.loreExampleFighter,
                  l10n.loreExampleSpeed,
                ],
              ),
              const _GameData(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Questions A.V.A can answer. Read, not pressed: no hover, no ripple.
class _Examples extends StatelessWidget {
  const _Examples({required this.label, required this.questions});

  final String label;
  final List<String> questions;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(label,
              style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
          for (final question in questions)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: AvaTheme.fieldBorder),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                child: Text(question, style: const TextStyle(fontSize: 12)),
              ),
            ),
        ],
      );
}

/// "4.10.3-LIVE.13165946" → "4.10.3"; a test channel stays named ("4.11.0
/// PTU").
String shortGameVersion(String version) {
  final parts = version.split('-');
  if (parts.length < 2) return version;
  final channel = parts[1].split('.').first;
  return channel == 'LIVE' ? parts.first : '${parts.first} $channel';
}

/// What the game data box says right now.
typedef _Box = ({
  IconData icon,
  Color color,
  String title,
  String? detail,
  double? progress,
  String? percent,
  bool install,
});

/// The installed game data and its updates in one box: what is there, what is
/// new, and the one thing to do about it. "Check for updates" only runs when
/// pressed (the app never checks on its own); "Restore previous version" waits
/// behind the menu.
class _GameData extends ConsumerWidget {
  const _GameData();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final status = ref.watch(corpusUpdateProvider);
    final controller = ref.read(corpusUpdateProvider.notifier);
    final canRestore =
        ref.watch(corpusUpdaterProvider).value?.canRestore ?? false;
    final busy = status is CorpusUpdateChecking ||
        status is CorpusUpdateDownloading;
    final box = _describe(l10n, ref, status);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AvaTheme.fieldOnCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AvaTheme.fieldBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(box.icon, size: 20, color: box.color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(box.title, style: const TextStyle(fontSize: 13)),
                      if (box.detail case final detail?)
                        Text(detail,
                            style: TextStyle(
                                color: AvaTheme.textDim, fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (box.percent case final percent?)
                  Text(percent,
                      style:
                          TextStyle(color: AvaTheme.textDim, fontSize: 12))
                else if (box.install)
                  FilledButton(
                    onPressed: controller.install,
                    child: Text(l10n.loreUpdateInstall),
                  )
                else
                  OutlinedButton(
                    onPressed: busy ? null : controller.check,
                    child: Text(l10n.loreUpdateCheck),
                  ),
                if (canRestore && !busy)
                  PopupMenuButton<void>(
                    tooltip: l10n.loreUpdateMore,
                    icon: Icon(Icons.more_vert,
                        size: 18, color: AvaTheme.textDim),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        onTap: controller.restorePrevious,
                        child: Text(l10n.loreUpdateRestore),
                      ),
                    ],
                  )
                else
                  const SizedBox(width: 6),
              ],
            ),
            if (box.progress case final progress?)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 6, 0),
                child: LinearProgressIndicator(value: progress),
              ),
          ],
        ),
      ),
    );
  }

  /// An update's news comes first, then what is installed.
  _Box _describe(AppL10n l10n, WidgetRef ref, CorpusUpdateStatus status) {
    final meta = ref.watch(corpusMetaProvider);
    final installed = meta.value?['gameVersion'];
    final version = installed == null ? null : shortGameVersion(installed);

    _Box box(IconData icon, Color color, String title,
            [String? detail, double? progress, bool install = false]) =>
        (
          icon: icon,
          color: color,
          title: title,
          detail: detail,
          progress: progress,
          percent: progress == null ? null : '${(progress * 100).floor()}%',
          install: install,
        );

    switch (status) {
      case CorpusUpdateDownloading(
          :final received,
          :final total,
          :final gameVersion
        ):
        return box(
          Icons.download_rounded,
          AvaTheme.accent,
          l10n.loreUpdateDownloading(shortGameVersion(gameVersion)),
          null,
          total == 0 ? 0 : (received / total).clamp(0, 1).toDouble(),
        );
      case CorpusUpdateChecked(result: CorpusUpdateAvailable(:final latest)):
        final next = shortGameVersion(latest.gameVersion);
        final size =
            l10n.loreUpdateSize((latest.bytes / 1e6).toStringAsFixed(0));
        return box(
          Icons.download_rounded,
          AvaTheme.warn,
          next == version
              ? l10n.loreUpdateCorrected(next)
              : l10n.loreUpdateAvailable(next),
          version == null
              ? size
              : '${l10n.loreUpdateYouHave(version)} · $size',
          null,
          true,
        );
      case CorpusUpdateChecked(result: CorpusNeedsNewerApp(:final latest)):
        return box(
          Icons.warning_amber_rounded,
          AvaTheme.warn,
          l10n.loreUpdateNeedsApp,
          l10n.loreUpdateNeedsAppHint(shortGameVersion(latest.gameVersion)),
        );
      case CorpusUpdateChecked(result: CorpusCheckFailed(:final reason)):
      case CorpusUpdateFailed(:final reason):
        return box(Icons.error_outline_rounded, AvaTheme.danger,
            l10n.loreUpdateFailed, reason);
      default:
        break;
    }

    final checking = status is CorpusUpdateChecking;
    if (ref.watch(corpusStateProvider).value == CorpusState.outdated) {
      return box(
        Icons.warning_amber_rounded,
        AvaTheme.warn,
        l10n.loreDataOutdated,
        checking ? l10n.loreUpdateChecking : l10n.loreDataOutdatedHint,
      );
    }
    if (meta.isLoading && !meta.hasValue) {
      return box(Icons.storage_rounded, AvaTheme.textDim, l10n.loreDataName, '…');
    }
    if (meta.value == null) {
      return box(
        Icons.download_rounded,
        AvaTheme.textDim,
        l10n.loreDataMissing,
        checking ? l10n.loreUpdateChecking : l10n.loreDataMissingHint,
      );
    }

    final entries = int.tryParse(meta.value!['chunkCount'] ?? '');
    final note = switch (status) {
      CorpusUpdateChecked(result: CorpusUpToDate()) => l10n.loreDataUpToDate,
      CorpusUpdateInstalled(restored: true) => l10n.loreDataRestored,
      CorpusUpdateInstalled() => l10n.loreDataUpdated,
      _ => null,
    };
    final upToDate = note != null;
    return box(
      upToDate ? Icons.check_circle_outline_rounded : Icons.storage_rounded,
      upToDate ? AvaTheme.ok : AvaTheme.accent,
      l10n.loreDataTitle(version ?? '?'),
      checking
          ? l10n.loreUpdateChecking
          : [?note, if (entries != null) l10n.loreDataEntries(entries)]
              .join(' · '),
    );
  }
}
