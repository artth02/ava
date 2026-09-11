import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/intent/fast_path_intent_parser.dart';
import '../../../domain/intent_engine.dart';
import '../../../game/domain/entities/game_profile.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../theme/ava_theme.dart';

/// Vertical profile selector with auto-discovery status overlays (spec §5).
class ProfileSidebar extends ConsumerWidget {
  const ProfileSidebar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final active = ref.watch(activeProfileProvider);

    // Single profile in this build; list-driven for when more are added.
    final profiles = <GameProfile>[active];

    return Container(
      color: const Color(0xFF141922),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Row(
              children: [
                Icon(Icons.travel_explore, color: AvaTheme.accent, size: 18),
                const SizedBox(width: 8),
                Text('A.V.A',
                    style: TextStyle(
                      color: AvaTheme.accent,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 3,
                    )),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Text(l10n.sidebarProfiles.toUpperCase(),
                style: TextStyle(
                    color: AvaTheme.textDim, fontSize: 11, letterSpacing: 2)),
          ),
          for (final p in profiles)
            _ProfileTile(
              profile: p,
              selected: p.id == active.id,
              onTap: () => ref.read(activeProfileProvider.notifier).select(p),
            ),
          const Spacer(),
          const Divider(height: 1),
          const _IntentStatusRow(),
        ],
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.profile,
    required this.selected,
    required this.onTap,
  });

  final GameProfile profile;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final (IconData icon, Color color, String label) = switch (
        profile.discoveryStatus) {
      DiscoveryStatus.discovered => (
          Icons.check_circle,
          AvaTheme.ok,
          l10n.statusDiscovered
        ),
      DiscoveryStatus.missing => (
          Icons.warning_amber_rounded,
          AvaTheme.warn,
          l10n.statusMissing
        ),
      DiscoveryStatus.unknown => (
          Icons.help_outline,
          AvaTheme.textDim,
          l10n.statusUnknown
        ),
    };

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: selected ? AvaTheme.accent : Colors.transparent,
              width: 2,
            ),
          ),
          color: selected ? AvaTheme.surfaceHi : Colors.transparent,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(profile.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(label,
                      style: TextStyle(color: color, fontSize: 11)),
                ],
              ),
            ),
            Icon(icon, color: color, size: 16),
          ],
        ),
      ),
    );
  }
}

class _IntentStatusRow extends ConsumerWidget {
  const _IntentStatusRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final engine = ref.watch(intentEngineProvider);
    final parserAsync = ref.watch(intentParserProvider);

    // `keyword` is a deliberate choice, not a degradation — anything else
    // resolving to a bare FakeIntentParser means its real engine didn't load
    // (e.g. the embedding model isn't installed) and we fell back.
    final (Color c, String text) = parserAsync.maybeWhen(
      data: (parser) => (engine == IntentEngine.keyword ||
              parser is FastPathIntentParser)
          ? (AvaTheme.ok, l10n.intentEngineReady(engine.name))
          : (AvaTheme.warn, l10n.intentEngineOffline),
      orElse: () => (AvaTheme.textDim, '…'),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(
            color: c, shape: BoxShape.circle,
          )),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
          ),
        ],
      ),
    );
  }
}
