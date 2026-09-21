import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/setup/artifact_manifest.dart';
import '../../core/setup/dependency.dart';
import '../../l10n/app_localizations.dart';
import '../providers/dependency_install_provider.dart';
import '../theme/ava_theme.dart';

/// `310 MB` — sizes as the settings screens show them.
String formatMegabytes(int bytes) => '${(bytes / 1048576).round()} MB';

/// The download button that sits in front of an option in a dropdown menu whose
/// files are not on this machine yet (nothing when [show] is false). Pressing it
/// closes the menu without choosing the option and starts the download; while it
/// runs, the button gives way to a progress ring.
class InstallLeading extends ConsumerWidget {
  const InstallLeading({super.key, required this.id, required this.show});

  final DependencyId id;
  final bool show;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!show) return const SizedBox.shrink();
    final l10n = AppL10n.of(context);
    final spec = kManifest[id]!.spec;
    final install = ref.watch(installsProvider.select((m) => m[id])) ??
        const InstallState.idle();

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: SizedBox(
        width: 28,
        height: 28,
        child: install.isRunning
            ? Padding(
                padding: const EdgeInsets.all(6),
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  value: install.progress?.fraction,
                ),
              )
            : IconButton(
                padding: EdgeInsets.zero,
                iconSize: 18,
                color: AvaTheme.accent,
                tooltip: l10n.installDownload(
                    spec.title, formatMegabytes(spec.downloadBytes)),
                icon: const Icon(Icons.download_rounded),
                onPressed: () {
                  // Close the menu (nothing is chosen), then download.
                  Navigator.of(context).pop();
                  ref.read(installsProvider.notifier).start(id);
                },
              ),
      ),
    );
  }
}

/// Progress of a download under the dropdown that started it: a bar and a Cancel
/// while it downloads, "Unpacking…" while it unpacks, the reason and a Retry when
/// it failed. Shows whichever of [ids] is active; nothing at all otherwise.
class InstallProgressRow extends ConsumerWidget {
  const InstallProgressRow({super.key, required this.ids});

  final List<DependencyId> ids;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final installs = ref.watch(installsProvider);
    DependencyId? active;
    for (final id in ids) {
      final s = installs[id];
      if (s != null && s.status != InstallStatus.idle) {
        active = id;
        break;
      }
    }
    if (active == null) return const SizedBox.shrink();

    final l10n = AppL10n.of(context);
    final notifier = ref.read(installsProvider.notifier);
    final install = installs[active]!;
    final dim = TextStyle(color: AvaTheme.textDim, fontSize: 12);

    if (install.status == InstallStatus.failed) {
      final id = active;
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Icon(Icons.error_outline, size: 16, color: AvaTheme.warn),
            const SizedBox(width: 8),
            Expanded(
              child: Text(l10n.installFailed(install.error ?? ''), style: dim),
            ),
            TextButton(
              onPressed: () => notifier.start(id),
              child: Text(l10n.installRetry.toUpperCase()),
            ),
          ],
        ),
      );
    }

    final tick = install.progress!;
    final name = install.stepTitle;
    final downloading = tick.phase == DownloadPhase.downloading;
    final text = switch (tick.phase) {
      DownloadPhase.downloading when tick.total != null =>
        l10n.installDownloadingProgress(name, formatMegabytes(tick.received),
            formatMegabytes(tick.total!)),
      DownloadPhase.downloading || DownloadPhase.connecting =>
        l10n.installDownloading(name),
      _ => l10n.installUnpacking(name),
    };
    final id = active;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(text, style: dim)),
              if (install.canCancel)
                TextButton(
                  onPressed: () => notifier.cancel(id),
                  child: Text(l10n.installCancel.toUpperCase()),
                ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              minHeight: 4,
              value: downloading ? tick.fraction : null,
            ),
          ),
        ],
      ),
    );
  }
}
