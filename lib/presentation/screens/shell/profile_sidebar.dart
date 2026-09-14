import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/voice_listener.dart';
import '../../../data/intent/fast_path_intent_parser.dart';
import '../../../domain/intent_engine.dart';
import '../../../game/domain/entities/game_profile.dart';
import '../../../game/presentation/widgets/game_icon.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/audio_providers.dart';
import '../../providers/listening_providers.dart';
import '../../theme/ava_theme.dart';
import '../settings/settings_dialog.dart';

/// Vertical game selector with auto-discovery status overlays (spec §5).
/// Collapsible to an icon rail; reads as a layer sitting above the tactical
/// panel (shadow toward the panel, on `AvaTheme.surface`).
class ProfileSidebar extends ConsumerWidget {
  const ProfileSidebar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeProfileProvider);
    final collapsed = ref.watch(sidebarCollapsedProvider);

    // Single profile in this build; list-driven for when more are added.
    final profiles = <GameProfile>[active];

    return Container(
      decoration: BoxDecoration(
        color: AvaTheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(4, 0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(collapsed: collapsed),
          for (final p in profiles)
            _GameTile(
              profile: p,
              selected: p.id == active.id,
              collapsed: collapsed,
              onTap: () => ref.read(activeProfileProvider.notifier).select(p),
            ),
          const Spacer(),
          if (!collapsed) ...[
            Divider(height: 1, color: AvaTheme.dividerLow),
            const _StatusBlock(),
          ],
          Divider(height: 1, color: AvaTheme.dividerLow),
          _SettingsRow(collapsed: collapsed),
        ],
      ),
    );
  }
}

// Game-selector only — no A.V.A branding or voice feedback here (spec §5):
// the state logo and mic status live in the tactical panel's header instead.
// The whole row (label + chevron) is one tap target for the collapse
// toggle, not just the icon — a plain Icon here, not a nested IconButton.
class _Header extends ConsumerWidget {
  const _Header({required this.collapsed});

  final bool collapsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    void toggle() => ref.read(sidebarCollapsedProvider.notifier).toggle();

    if (collapsed) {
      return InkWell(
        onTap: toggle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
          child: Center(
            child: Icon(Icons.chevron_right, size: 16, color: AvaTheme.textDim),
          ),
        ),
      );
    }

    return InkWell(
      onTap: toggle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        // Sidebar width and this Row's layout switch on independent
        // clocks — AnimatedContainer eases the width over 180ms
        // (home_shell.dart) while `collapsed` flips this branch instantly —
        // so mid-animation frames can be narrower than this Row's natural
        // size. Clip rather than error.
        child: ClipRect(
          child: Row(
            children: [
              Flexible(
                child: Text(l10n.sidebarGames.toUpperCase(),
                    overflow: TextOverflow.clip,
                    softWrap: false,
                    style: TextStyle(
                        color: AvaTheme.textDim,
                        fontSize: 11,
                        letterSpacing: 2)),
              ),
              const Spacer(),
              Icon(Icons.chevron_left, size: 16, color: AvaTheme.textDim),
            ],
          ),
        ),
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.profile,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  final GameProfile profile;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tile = InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
            horizontal: collapsed ? 0 : 16, vertical: collapsed ? 10 : 12),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: selected ? AvaTheme.accent : Colors.transparent,
              width: 2,
            ),
          ),
          color: selected ? AvaTheme.surfaceHi : Colors.transparent,
        ),
        child: collapsed
            ? Center(child: GameIcon(profile: profile, size: 44))
            : Row(
                children: [
                  GameIcon(profile: profile, size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(profile.displayName,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
      ),
    );
    return collapsed ? Tooltip(message: profile.displayName, child: tile) : tile;
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.collapsed});

  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final row = InkWell(
      onTap: () => showSettingsDialog(context),
      child: Padding(
        padding: EdgeInsets.symmetric(
            horizontal: collapsed ? 0 : 16, vertical: collapsed ? 10 : 12),
        child: collapsed
            ? Center(child: Icon(Icons.settings, size: 20, color: AvaTheme.textDim))
            // Same width/collapsed-timing race as _Header above — clip
            // rather than error during the collapse/expand animation.
            : ClipRect(
                child: Row(
                  children: [
                    Icon(Icons.settings, size: 18, color: AvaTheme.textDim),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(l10n.sidebarSettings,
                          overflow: TextOverflow.clip,
                          softWrap: false,
                          style: TextStyle(
                              color: AvaTheme.textDim,
                              fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              ),
      ),
    );
    return collapsed ? Tooltip(message: l10n.sidebarSettings, child: row) : row;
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

    // Live listening state — an icon (not a dot, unlike the lines above)
    // since it already has its own icon per phase, moved here from the
    // tactical panel header.
    final voiceState = ref.watch(voicePipelineProvider);
    final (IconData micStateIcon, Color micStateColor, String micStateText) =
        switch (voiceState) {
      _ when !voiceState.enabled => (Icons.mic_off, AvaTheme.textDim, l10n.micIdle),
      _ when voiceState.blockedBy == VoiceBlock.permission =>
        (Icons.mic_off, AvaTheme.warn, l10n.micBlocked),
      _ when voiceState.blockedBy == VoiceBlock.engine =>
        (Icons.mic_none, AvaTheme.textDim, l10n.micNoEngine),
      _ => switch (voiceState.phase) {
          VoiceListenerPhase.hearing =>
            (Icons.graphic_eq, AvaTheme.ok, l10n.micHearing),
          VoiceListenerPhase.transcribing =>
            (Icons.pending, AvaTheme.accent, l10n.micTranscribing),
          VoiceListenerPhase.listening =>
            (Icons.mic, AvaTheme.ok, l10n.micListening),
          VoiceListenerPhase.stopped =>
            (Icons.mic_off, AvaTheme.textDim, l10n.micIdle),
        },
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StatusIconLine(
              icon: micStateIcon, color: micStateColor, text: micStateText),
          const SizedBox(height: 6),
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

class _StatusIconLine extends StatelessWidget {
  const _StatusIconLine(
      {required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Same fixed-width, centered leading column as _StatusLine's dot
        // (see _kStatusLeadWidth) — the icon (12px) is wider than the dot
        // (8px), so centering it in a box that size overflowed both edges
        // and visually shifted it left of the dots above/below it.
        SizedBox(
          width: _kStatusLeadWidth,
          height: _kStatusLeadWidth,
          child: Center(child: Icon(icon, size: 12, color: color)),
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

// Shared leading-column width for _StatusLine's dot and _StatusIconLine's
// icon, so both center on the same axis and neither overflows its column.
const _kStatusLeadWidth = 14.0;

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: _kStatusLeadWidth,
          height: _kStatusLeadWidth,
          child: Center(
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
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
