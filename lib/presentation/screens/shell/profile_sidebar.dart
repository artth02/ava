import 'dart:math' as math;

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
import '../../../game/presentation/screens/configuration_dialog.dart';
import '../settings/settings_dialog.dart';

// Sidebar geometry shared with HomeShell, whose panel tab is drawn from it: the
// selected game tile must sit exactly at [kSidebarHeaderHeight] +
// index * [kGameTileHeight].
const double kSidebarExpandedWidth = 232;
const double kSidebarCollapsedWidth = 72;
const double kSidebarHeaderHeight = 48;
const double kGameTileHeight = 64;
const double kSidebarTabLeft = 8;

/// Vertical game selector with auto-discovery status overlays (spec §5).
/// Collapsible to an icon rail. Sits on the window background; the selected
/// game is joined to the tactical panel by HomeShell's curved tab.
class ProfileSidebar extends ConsumerWidget {
  const ProfileSidebar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeProfileProvider);
    final collapsed = ref.watch(sidebarCollapsedProvider);
    final detected = ref.watch(gameRunningProvider).value ?? false;

    final profiles = ref.watch(availableProfilesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(collapsed: collapsed),
        for (final p in profiles)
          _GameTile(
            profile: p,
            selected: p.id == active.id,
            detected: detected,
            collapsed: collapsed,
            onTap: () => ref.read(activeProfileProvider.notifier).select(p),
          ),
        const Spacer(),
        Divider(height: 1, color: AvaTheme.dividerLow),
        _StatusBlock(collapsed: collapsed),
        Divider(height: 1, color: AvaTheme.dividerLow),
        _SettingsRow(collapsed: collapsed),
      ],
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

    final splashColor = AvaTheme.accent.withValues(alpha: 0.08);
    final highlightColor = AvaTheme.accent.withValues(alpha: 0.05);

    if (collapsed) {
      return InkWell(
        mouseCursor: AvaTheme.clickable,
        onTap: toggle,
        splashColor: splashColor,
        highlightColor: highlightColor,
        child: SizedBox(
          height: kSidebarHeaderHeight,
          child: Center(
            child: Icon(Icons.chevron_right, size: 16, color: AvaTheme.textDim),
          ),
        ),
      );
    }

    return InkWell(
      mouseCursor: AvaTheme.clickable,
      onTap: toggle,
      splashColor: splashColor,
      highlightColor: highlightColor,
      child: SizedBox(
        height: kSidebarHeaderHeight,
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          // Sidebar width and this Row's layout switch on independent
          // clocks — HomeShell eases the width over 180ms while `collapsed`
          // flips this branch instantly — so mid-animation frames can be
          // narrower than this Row's natural size. Clip rather than error.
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
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.profile,
    required this.selected,
    required this.detected,
    required this.collapsed,
    required this.onTap,
  });

  final GameProfile profile;
  final bool selected;

  /// The game's process is running (independent of focus).
  final bool detected;
  final bool collapsed;
  final VoidCallback onTap;

  Widget _icon(double size) {
    final icon = GameIcon(profile: profile, size: size);
    // Too small mid-animation for a badge to read.
    if (size < 30) return icon;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        icon,
        Positioned(right: -3, bottom: -3, child: _DetectedBadge(detected)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final status = detected
        ? l10n.gameDetected(profile.displayName)
        : l10n.gameNotDetected(profile.displayName);
    // The selected tile has no fill of its own: the panel's curved tab is
    // painted behind it (see TabbedPanel), so it reads as part of the panel.
    Widget row(BuildContext context) {
      if (collapsed) return Center(child: _icon(44));
      // Unlike _Header/_SettingsRow (whose fixed leading elements are
      // narrow enough to always fit), GameIcon(40) + the 10px gap
      // alone exceed the ~38px the sidebar passes through mid
      // expand/collapse animation — no Flexible/ClipRect can make
      // non-flex children fit space smaller than their sum, so
      // RenderFlex keeps logging an overflow every frame regardless
      // of clipping. Measure the real available width instead of
      // trusting the instantly-flipped `collapsed` flag, and fall
      // back to a width-clamped icon (same as the collapsed branch)
      // until there's actually room for the full row.
      return LayoutBuilder(
        builder: (context, constraints) {
          const rowMinWidth = 54.0; // icon(40) + gap(10) + a sliver of text
          const cogMinWidth = 160.0; // room for the name plus the cog
          if (constraints.maxWidth < rowMinWidth) {
            return Center(child: _icon(math.max(1.0, constraints.maxWidth)));
          }
          return Row(
            children: [
              Expanded(
                child: Tooltip(
                  message: status,
                  child: Row(
                    children: [
                      _icon(40),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(profile.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            softWrap: false,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
              ),
              // Game-specific configuration, right-aligned on the game's row.
              if (constraints.maxWidth >= cogMinWidth)
                IconButton(
                  icon: Icon(Icons.settings_outlined,
                      size: 18, color: AvaTheme.textDim),
                  tooltip: l10n.configurationTitle,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => showConfigurationDialog(context),
                ),
            ],
          );
        },
      );
    }

    final tile = SizedBox(
      height: kGameTileHeight,
      child: Padding(
        padding: const EdgeInsets.only(left: kSidebarTabLeft),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            mouseCursor: AvaTheme.clickable,
            borderRadius: BorderRadius.circular(10),
            hoverColor: selected ? Colors.transparent : AvaTheme.surface,
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.only(left: collapsed ? 0 : 8, right: 4),
              child: row(context),
            ),
          ),
        ),
      ),
    );
    // Expanded: the status tooltip is on the name area (the cog has its own);
    // collapsed: only the icon is left, so the whole tile carries it.
    return collapsed ? Tooltip(message: status, child: tile) : tile;
  }
}

/// Small corner badge on the game icon: a green check when the game's process
/// is detected, a dim empty ring when it isn't.
class _DetectedBadge extends StatelessWidget {
  const _DetectedBadge(this.detected);

  final bool detected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: detected ? AvaTheme.ok : AvaTheme.surface,
        border: Border.all(
          color: detected ? AvaTheme.surface : AvaTheme.textDim,
          width: detected ? 2 : 1.5,
        ),
      ),
      child: detected
          ? Icon(Icons.check, size: 8, color: AvaTheme.surface)
          : null,
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.collapsed});

  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final row = InkWell(
      mouseCursor: AvaTheme.clickable,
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
  const _StatusBlock({required this.collapsed});

  final bool collapsed;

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
      padding:
          EdgeInsets.symmetric(horizontal: collapsed ? 0 : 16, vertical: 12),
      child: Column(
        crossAxisAlignment:
            collapsed ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          _StatusIconLine(
              icon: micStateIcon,
              color: micStateColor,
              text: micStateText,
              collapsed: collapsed),
          const SizedBox(height: 6),
          _StatusLine(
              color: intentColor,
              text: '${l10n.statusIntentLabel} $intentText',
              collapsed: collapsed),
          const SizedBox(height: 6),
          _StatusLine(
              color: micColor,
              text: '${l10n.statusMicLabel} $micText',
              collapsed: collapsed),
          const SizedBox(height: 6),
          _StatusLine(
              color: sttColor,
              text: '${l10n.statusSttLabel} $sttText',
              collapsed: collapsed),
        ],
      ),
    );
  }
}

class _StatusIconLine extends StatelessWidget {
  const _StatusIconLine({
    required this.icon,
    required this.color,
    required this.text,
    required this.collapsed,
  });

  final IconData icon;
  final Color color;
  final String text;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    // Same fixed-width, centered leading column as _StatusLine's dot
    // (see _kStatusLeadWidth) — the icon (12px) is wider than the dot
    // (8px), so centering it in a box that size overflowed both edges
    // and visually shifted it left of the dots above/below it.
    final marker = SizedBox(
      width: _kStatusLeadWidth,
      height: _kStatusLeadWidth,
      child: Center(child: Icon(icon, size: 12, color: color)),
    );
    // Collapsed: just the marker, centered in the icon rail — no label to
    // show, same vertical slot as the expanded row.
    if (collapsed) return marker;
    return Row(
      children: [
        marker,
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
  const _StatusLine(
      {required this.color, required this.text, required this.collapsed});

  final Color color;
  final String text;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final marker = SizedBox(
      width: _kStatusLeadWidth,
      height: _kStatusLeadWidth,
      child: Center(
        child: Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    );
    if (collapsed) return marker;
    return Row(
      children: [
        marker,
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style: TextStyle(color: AvaTheme.textDim, fontSize: 11)),
        ),
      ],
    );
  }
}
