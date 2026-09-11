import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/actionmaps_locator.dart';
import '../../domain/entities/keybind.dart';
import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/app_providers.dart';
import '../../../presentation/theme/ava_theme.dart';

/// Real-time `LIKE %text%` binding browser (spec §5).
class KeybindSearchView extends ConsumerWidget {
  const KeybindSearchView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final filter = ref.watch(keybindFilterProvider);
    final runtime = ref.watch(runtimeProvider);

    return runtime.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Center(child: Text('$e')),
      data: (r) {
        final results = r.keybinds.search(filter);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _BindingsSourceBar(),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                decoration: InputDecoration(
                  hintText: l10n.searchBindingsHint,
                  prefixIcon: const Icon(Icons.search, size: 18),
                ),
                onChanged: (v) =>
                    ref.read(keybindFilterProvider.notifier).state = v,
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: results.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) => _KeybindRow(bind: results[i]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BindingsSourceBar extends ConsumerWidget {
  const _BindingsSourceBar();

  Future<void> _browse(WidgetRef ref) async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Select your Star Citizen actionmaps.xml',
      type: FileType.custom,
      allowedExtensions: ['xml'],
    );
    final path = files.isEmpty ? null : files.single.path;
    if (path != null) {
      await ref.read(keybindOverridePathProvider.notifier).set(path);
      ref.invalidate(runtimeProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final explicit = ref.watch(keybindOverridePathProvider);
    final auto = ref.watch(keybindAutoDiscoverProvider);
    final active = ref.watch(activeActionmapsPathProvider);
    final discovered = ref.watch(discoveredActionmapsProvider);

    final activePath = active.valueOrNull;
    final (IconData icon, Color color, String text) = activePath == null
        ? (Icons.folder_off, AvaTheme.textDim, l10n.bindingsUsingDefaults)
        : (
            Icons.description,
            AvaTheme.ok,
            '${_basename(activePath)}'
                '${explicit == null ? _channelSuffix(discovered, activePath) : ' · ${l10n.bindingsManual}'}',
          );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(text,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontSize: 11)),
              ),
              TextButton(
                onPressed: () => _browse(ref),
                child: Text(l10n.bindingsBrowse.toUpperCase(),
                    style: const TextStyle(fontSize: 10)),
              ),
              if (explicit != null)
                TextButton(
                  onPressed: () async {
                    await ref
                        .read(keybindOverridePathProvider.notifier)
                        .set(null);
                    ref.invalidate(runtimeProvider);
                  },
                  child: Text(l10n.bindingsClear.toUpperCase(),
                      style: const TextStyle(fontSize: 10)),
                ),
              IconButton(
                tooltip: l10n.bindingsRescan,
                iconSize: 15,
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  ref.invalidate(discoveredActionmapsProvider);
                  ref.invalidate(runtimeProvider);
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          Row(
            children: [
              Text(l10n.bindingsAutoDetect.toUpperCase(),
                  style: TextStyle(
                      color: AvaTheme.textDim,
                      fontSize: 10,
                      letterSpacing: 1.2)),
              const SizedBox(width: 6),
              Switch(
                value: auto,
                onChanged: (v) async {
                  await ref
                      .read(keybindAutoDiscoverProvider.notifier)
                      .set(v);
                  ref.invalidate(runtimeProvider);
                },
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              const Spacer(),
              discovered.maybeWhen(
                data: (list) => Text(
                  l10n.bindingsFoundCount(list.length),
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 10),
                ),
                orElse: () => const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _basename(String path) =>
      path.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).last;

  String _channelSuffix(
    AsyncValue<List<ActionmapsFile>> discovered,
    String path,
  ) {
    final list = discovered.valueOrNull;
    if (list == null) return '';
    for (final f in list) {
      if (f.path == path && f.channel.isNotEmpty) return ' · ${f.channel}';
    }
    return '';
  }
}

class _KeybindRow extends StatelessWidget {
  const _KeybindRow({required this.bind});

  final Keybind bind;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final (Color badgeColor, String badge) = !bind.isBound
        ? (AvaTheme.textDim, l10n.bindingsUnbound)
        : bind.isInjectable
            ? (AvaTheme.ok, l10n.bindingsInjectable)
            : (AvaTheme.warn, bind.device.name);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(bind.action,
                    style: const TextStyle(
                        fontFamily: 'monospace', fontSize: 12.5)),
                const SizedBox(height: 2),
                Text(bind.actionMap,
                    style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
              ],
            ),
          ),
          if (bind.rawInput.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: AvaTheme.surfaceHi,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(bind.rawInput,
                  style: const TextStyle(
                      fontFamily: 'monospace', fontSize: 12)),
            ),
          Text(badge.toUpperCase(),
              style: TextStyle(color: badgeColor, fontSize: 10, letterSpacing: 1)),
        ],
      ),
    );
  }
}
