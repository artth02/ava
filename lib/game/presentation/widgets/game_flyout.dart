import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/app_providers.dart';
import '../../../presentation/providers/lore_providers.dart';
import '../../../presentation/providers/persona_providers.dart';
import '../../../presentation/providers/telemetry_providers.dart';
import '../../../presentation/theme/ava_theme.dart';
import '../../domain/entities/game_profile.dart';
import '../../domain/telemetry/telemetry_link.dart';
import '../screens/configuration_dialog.dart';

/// How long the pointer may be away from the tile and the flyout before the
/// flyout closes: crossing the gap between them must not lose it.
const kFlyoutCloseDelay = Duration(milliseconds: 160);

const double kFlyoutWidth = 232;

/// [child], the game's tile in the collapsed sidebar, with a flyout beside it
/// while the pointer is on either: the game's state, a shortcut to each
/// configuration section and the whole configuration. Shown through an
/// `OverlayPortal`, never a `Tooltip` (see CLAUDE.md "Main page").
class GameFlyoutTarget extends StatefulWidget {
  const GameFlyoutTarget({
    super.key,
    required this.profile,
    required this.detected,
    required this.child,
  });

  final GameProfile profile;

  /// The game's process is running.
  final bool detected;
  final Widget child;

  @override
  State<GameFlyoutTarget> createState() => _GameFlyoutTargetState();
}

class _GameFlyoutTargetState extends State<GameFlyoutTarget> {
  final _flyout = OverlayPortalController();
  final _link = LayerLink();
  Timer? _close;

  void _open() {
    _close?.cancel();
    if (!_flyout.isShowing) _flyout.show();
  }

  void _scheduleClose() {
    _close?.cancel();
    _close = Timer(kFlyoutCloseDelay, () {
      if (mounted && _flyout.isShowing) _flyout.hide();
    });
  }

  void _openConfiguration(ConfigSection section) {
    _close?.cancel();
    _flyout.hide();
    showConfigurationDialog(context, section: section);
  }

  @override
  void dispose() {
    _close?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final status = widget.detected
        ? l10n.gameDetected(widget.profile.displayName)
        : l10n.gameNotDetected(widget.profile.displayName);
    return MouseRegion(
      onEnter: (_) => _open(),
      onExit: (_) => _scheduleClose(),
      child: CompositedTransformTarget(
        link: _link,
        child: OverlayPortal(
          controller: _flyout,
          overlayChildBuilder: (_) => Positioned(
            left: 0,
            top: 0,
            child: CompositedTransformFollower(
              link: _link,
              showWhenUnlinked: false,
              targetAnchor: Alignment.topRight,
              followerAnchor: Alignment.topLeft,
              // Over the tile's edge a little, so the pointer never leaves both.
              offset: const Offset(-6, 4),
              child: MouseRegion(
                onEnter: (_) => _open(),
                onExit: (_) => _scheduleClose(),
                child: GameFlyout(
                  profile: widget.profile,
                  detected: widget.detected,
                  onOpen: _openConfiguration,
                ),
              ),
            ),
          ),
          // The tile says the state to a screen reader: the flyout is for the pointer.
          child: Semantics(label: status, child: widget.child),
        ),
      ),
    );
  }
}

/// What a section says about itself on its row.
typedef FlyoutDetail = ({String text, Color? color});

/// Where "Live data" stands, in a few words.
FlyoutDetail liveDataDetail(
  AppL10n l10n,
  bool enabled,
  TelemetryStatus? status,
) {
  if (!enabled) return (text: l10n.flyoutOff, color: null);
  return switch (status) {
    TelemetryStatus.connected => (
      text: l10n.liveDataConnected,
      color: AvaTheme.ok,
    ),
    TelemetryStatus.gameNotRunning => (
      text: l10n.flyoutLiveWaiting,
      color: null,
    ),
    TelemetryStatus.passphraseNeeded => (
      text: l10n.flyoutLiveNeedsPassphrase,
      color: AvaTheme.warn,
    ),
    TelemetryStatus.passphraseRefused => (
      text: l10n.flyoutLiveRefused,
      color: AvaTheme.danger,
    ),
    TelemetryStatus.frozen || TelemetryStatus.notOffered => (
      text: l10n.flyoutLiveProblem,
      color: AvaTheme.warn,
    ),
    TelemetryStatus.off ||
    TelemetryStatus.connecting ||
    null => (text: l10n.liveDataConnecting, color: null),
  };
}

class GameFlyout extends ConsumerWidget {
  const GameFlyout({
    super.key,
    required this.profile,
    required this.detected,
    required this.onOpen,
  });

  final GameProfile profile;
  final bool detected;
  final ValueChanged<ConfigSection> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final commands = ref.watch(enabledCommandsProvider).length;
    final lore = ref.watch(loreEnabledProvider);
    final live = liveDataDetail(
      l10n,
      ref.watch(telemetryEnabledProvider),
      ref.watch(telemetryProvider).value?.status,
    );
    final dim = TextStyle(color: AvaTheme.textDim, fontSize: 11);

    // The soft shadow of the hover toasts: a Material's elevation draws a hard block here.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 22,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: AvaTheme.bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AvaTheme.fieldBorder),
        ),
        child: SizedBox(
          width: kFlyoutWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.displayName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        spacing: 6,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: detected ? AvaTheme.ok : AvaTheme.warn,
                            ),
                            child: const SizedBox.square(dimension: 6),
                          ),
                          Text(
                            detected ? l10n.gameRunning : l10n.gameNotRunning,
                            style: dim,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: AvaTheme.fieldBorder),
                const SizedBox(height: 4),
                _Item(
                  icon: Icons.keyboard_alt_outlined,
                  label: l10n.tacticalCommands,
                  detail: (text: l10n.flyoutKeybindsOn(commands), color: null),
                  onTap: () => onOpen(ConfigSection.keybinds),
                ),
                _Item(
                  icon: Icons.travel_explore,
                  label: l10n.loreSectionLabel,
                  detail: (
                    text: lore ? l10n.flyoutOn : l10n.flyoutOff,
                    color: null,
                  ),
                  onTap: () => onOpen(ConfigSection.lore),
                ),
                _Item(
                  icon: Icons.sensors,
                  label: l10n.liveDataLabel,
                  detail: live,
                  onTap: () => onOpen(ConfigSection.liveData),
                ),
                _Item(
                  icon: Icons.theater_comedy_outlined,
                  label: l10n.personaSectionLabel,
                  detail: (
                    text: ref.watch(personaEnabledProvider) ? l10n.flyoutOn : l10n.flyoutOff,
                    color: null,
                  ),
                  onTap: () => onOpen(ConfigSection.persona),
                ),
                const SizedBox(height: 4),
                Divider(height: 1, color: AvaTheme.fieldBorder),
                const SizedBox(height: 4),
                _Item(
                  icon: Icons.settings_outlined,
                  label: l10n.flyoutAllConfiguration,
                  accent: true,
                  onTap: () => onOpen(ConfigSection.keybinds),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final FlyoutDetail? detail;
  final bool accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    mouseCursor: AvaTheme.clickable,
    hoverColor: AvaTheme.surfaceHi,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        spacing: 10,
        children: [
          Icon(
            icon,
            size: 16,
            color: accent ? AvaTheme.accent : AvaTheme.textDim,
          ),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: accent ? AvaTheme.accent : AvaTheme.text,
              ),
            ),
          ),
          if (detail case final detail?)
            Text(
              detail.text,
              style: TextStyle(
                fontSize: 11,
                color: detail.color ?? AvaTheme.textDim,
              ),
            ),
        ],
      ),
    ),
  );
}
