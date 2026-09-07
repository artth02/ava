import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/entities/keybind.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../theme/ava_theme.dart';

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
