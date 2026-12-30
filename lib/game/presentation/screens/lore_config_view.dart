import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/corpus_update_providers.dart';
import '../../../presentation/providers/lore_providers.dart';
import '../../../presentation/theme/ava_theme.dart';
import '../../../presentation/widgets/settings_card.dart';
import '../../../presentation/widgets/smooth_scroll.dart';
import '../../../presentation/widgets/soft_scroll_edges.dart';
import '../../data/db/universe_db_locator.dart' show CorpusState;
import '../../data/lore/sync/sync_plan.dart';
import '../../domain/lore/game_version.dart';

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
              SettingsToggleRow(
                title: l10n.loreTurnLogTitle,
                subtitle: l10n.loreTurnLogSubtitle,
                value: ref.watch(loreTurnLogEnabledProvider),
                onChanged: (on) => ref.read(loreTurnLogEnabledProvider.notifier).set(on),
              ),
              SettingsToggleRow(
                title: l10n.loreAutoUpdateTitle,
                subtitle: l10n.loreAutoUpdateSubtitle,
                value: ref.watch(corpusAutoUpdateProvider),
                onChanged: (on) =>
                    ref.read(corpusAutoUpdateProvider.notifier).set(on),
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

/// "just now", "5 min ago", "3 h ago", "2 days ago".
String agoText(AppL10n l10n, DateTime at, DateTime now) {
  final ago = now.difference(at);
  if (ago.inMinutes < 1) return l10n.agoJustNow;
  if (ago.inHours < 1) return l10n.agoMinutes(ago.inMinutes);
  if (ago.inDays < 1) return l10n.agoHours(ago.inHours);
  return l10n.agoDays(ago.inDays);
}

/// "Prices from today", by the pilot's own calendar.
String pricesText(AppL10n l10n, DateTime at, DateTime now) {
  DateTime day(DateTime t) {
    final local = t.toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  return switch (day(now).difference(day(at)).inDays) {
    <= 0 => l10n.lorePricesToday,
    1 => l10n.lorePricesYesterday,
    final days => l10n.lorePricesDaysAgo(days),
  };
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

/// The installed game data and its updates in one box: what is there and how
/// old it is, what is new, and the one thing to do about it. "Restore previous
/// version" waits behind the menu.
class _GameData extends ConsumerWidget {
  const _GameData();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final status = ref.watch(corpusUpdateProvider);
    final controller = ref.read(corpusUpdateProvider.notifier);
    final canRestore =
        ref.watch(corpusPreviousVersionProvider).value != null;
    final busy = status.busy;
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
                    onPressed: busy ? null : controller.checkNow,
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
          gameVersion == null
              ? l10n.loreUpdateDownloadingPrices
              : l10n.loreUpdateDownloading(shortGameVersion(gameVersion)),
          null,
          total == 0 ? 0 : (received / total).clamp(0, 1).toDouble(),
        );
      case CorpusUpdateChecked(result: final CorpusUpdateAvailable update):
        final game = update.game?.gameVersion;
        final next = game == null ? null : shortGameVersion(game);
        final size = l10n.loreUpdateSize(
            (update.bytes / 1e6).clamp(1, double.infinity).toStringAsFixed(0));
        return box(
          Icons.download_rounded,
          AvaTheme.warn,
          next == null
              ? l10n.loreUpdatePrices
              : next == version
                  ? l10n.loreUpdateCorrected(next)
                  : l10n.loreUpdateAvailable(next),
          version == null
              ? size
              : '${l10n.loreUpdateYouHave(version)} · $size',
          null,
          true,
        );
      case CorpusUpdateChecked(result: CorpusNeedsNewerApp(:final gameVersion)):
        return box(
          Icons.warning_amber_rounded,
          AvaTheme.warn,
          l10n.loreUpdateNeedsApp,
          l10n.loreUpdateNeedsAppHint(shortGameVersion(gameVersion)),
        );
      case CorpusUpdateChecked(result: CorpusCheckFailed(:final reason)):
      case CorpusUpdateFailed(:final reason):
        return box(Icons.error_outline_rounded, AvaTheme.danger,
            l10n.loreUpdateFailed, reason);
      default:
        break;
    }

    final working = switch (status) {
      CorpusUpdateChecking() => l10n.loreUpdateChecking,
      CorpusUpdateSwitching() => l10n.loreUpdateSwitching,
      _ => null,
    };
    if (ref.watch(corpusStateProvider).value == CorpusState.outdated) {
      return box(
        Icons.warning_amber_rounded,
        AvaTheme.warn,
        l10n.loreDataOutdated,
        working ?? l10n.loreDataOutdatedHint,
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
        working ?? l10n.loreDataMissingHint,
      );
    }

    final prices = DateTime.tryParse(meta.value!['pricesAt'] ?? '');
    final checked = ref.watch(corpusLastCheckedProvider).value;
    final now = DateTime.now();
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
      working ??
          [
            ?note,
            if (prices != null) pricesText(l10n, prices, now),
            if (checked != null)
              l10n.loreDataChecked(agoText(l10n, checked, now)),
          ].join(' · '),
    );
  }
}
