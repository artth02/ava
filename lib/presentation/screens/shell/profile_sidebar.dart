import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/intent/fast_path_intent_parser.dart';
import '../../../domain/intent_engine.dart';
import '../../../game/domain/entities/game_profile.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/audio_providers.dart';
import '../../providers/listening_providers.dart';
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
            child: Text(l10n.sidebarGames.toUpperCase(),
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
          const _StatusBlock(),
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
        child: Text(profile.displayName,
            style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class _StatusBlock extends ConsumerWidget {
  const _StatusBlock();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);

    // `keyword` is a deliberate choice, not a degradation — anything else
    // resolving to a bare FakeIntentParser means its real engine didn't load
    // (e.g. the embedding model isn't installed) and we fell back.
    final engine = ref.watch(intentEngineProvider);
    final parserAsync = ref.watch(intentParserProvider);
    final (Color intentColor, String intentText) = parserAsync.maybeWhen(
      data: (parser) =>
          (engine == IntentEngine.keyword || parser is FastPathIntentParser)
              ? (AvaTheme.ok, l10n.intentEngineReady(engine.name))
              : (AvaTheme.warn, l10n.intentEngineOffline),
      orElse: () => (AvaTheme.textDim, l10n.statusChecking),
    );

    final micPermission = ref.watch(micPermissionProvider);
    final devices = ref.watch(inputDevicesProvider);
    final (Color micColor, String micText) = micPermission.maybeWhen(
      data: (granted) => !granted
          ? (AvaTheme.warn, l10n.statusMicBlocked)
          : devices.maybeWhen(
              data: (list) => list.isEmpty
                  ? (AvaTheme.warn, l10n.statusMicNoDevice)
                  : (AvaTheme.ok, l10n.statusReady),
              orElse: () => (AvaTheme.textDim, l10n.statusChecking),
            ),
      orElse: () => (AvaTheme.textDim, l10n.statusChecking),
    );

    final sttReady = ref.watch(speechReadyProvider);
    final (Color sttColor, String sttText) = sttReady.maybeWhen(
      data: (ready) => ready
          ? (AvaTheme.ok, l10n.statusReady)
          : (AvaTheme.warn, l10n.statusNotReady),
      orElse: () => (AvaTheme.textDim, l10n.statusChecking),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StatusLine(
              color: intentColor, text: '${l10n.statusIntentLabel} $intentText'),
          const SizedBox(height: 6),
          _StatusLine(color: micColor, text: '${l10n.statusMicLabel} $micText'),
          const SizedBox(height: 6),
          _StatusLine(color: sttColor, text: '${l10n.statusSttLabel} $sttText'),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
        ),
      ],
    );
  }
}
