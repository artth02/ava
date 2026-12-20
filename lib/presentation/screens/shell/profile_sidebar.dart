import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/domain/entities/game_profile.dart';
import '../../../game/presentation/widgets/game_flyout.dart';
import '../../../game/presentation/widgets/game_icon.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../theme/ava_theme.dart';
import '../../../game/presentation/screens/configuration_dialog.dart';
import '../settings/settings_dialog.dart';
import 'voice_card.dart';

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
        const VoiceCard(),
        Divider(height: 1, color: AvaTheme.dividerLow),
        _SettingsRow(collapsed: collapsed),
      ],
    );
  }
}

// The game list with each game's state, then the voice card and Settings.
// The whole header row is the collapse toggle, not just its chevron.
class _Header extends ConsumerWidget {
  const _Header({required this.collapsed});

  final bool collapsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) => InkWell(
        mouseCursor: AvaTheme.clickable,
        onTap: () => ref.read(sidebarCollapsedProvider.notifier).toggle(),
        child: SizedBox(
          height: kSidebarHeaderHeight,
          child: Align(
            alignment: collapsed ? Alignment.center : Alignment.centerRight,
            child: Padding(
              padding: EdgeInsets.only(right: collapsed ? 0 : 12),
              child: Icon(
                  collapsed ? Icons.chevron_right : Icons.chevron_left,
                  size: 16,
                  color: AvaTheme.textDim),
            ),
          ),
        ),
      );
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

  Widget _icon(double size, {bool badge = false}) {
    final icon = GameIcon(profile: profile, size: size);
    // Too small mid-animation for a badge to read.
    if (!badge || size < 30) return icon;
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
    // The selected tile has no fill of its own: the panel's curved tab is
    // painted behind it (see TabbedPanel), so it reads as part of the panel.
    Widget row(BuildContext context) {
      if (collapsed) return Center(child: _icon(44, badge: true));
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
              _icon(40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        softWrap: false,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(detected ? l10n.gameRunning : l10n.gameNotRunning,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        softWrap: false,
                        style: TextStyle(
                            fontSize: 11,
                            color:
                                detected ? AvaTheme.ok : AvaTheme.textDim)),
                  ],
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
    // Collapsed: only the icon is left, so a flyout beside it carries the
    // state and the way into the game's configuration.
    return collapsed ? GameFlyoutTarget(profile: profile, detected: detected, child: tile) : tile;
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
