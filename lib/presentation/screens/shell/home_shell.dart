import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/tabbed_panel.dart';
import '../tactical/tactical_panel.dart';
import 'profile_sidebar.dart';

/// Root layout (spec §5): left profile rail + right tactical panel, joined by
/// a curved tab behind the selected game (see [TabbedPanel]).
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runtime = ref.watch(runtimeProvider);
    final collapsed = ref.watch(sidebarCollapsedProvider);
    final profiles = ref.watch(availableProfilesProvider);
    final active = ref.watch(activeProfileProvider);
    final selected = profiles.indexWhere((p) => p.id == active.id);
    assert(selected >= 0, 'the active profile must be in the sidebar list');

    return Scaffold(
      // One animation drives both the rail's width and the panel's edge, so
      // the tab stays glued to the sidebar while it collapses.
      body: TweenAnimationBuilder<double>(
        tween: Tween(
          end: collapsed ? kSidebarCollapsedWidth : kSidebarExpandedWidth,
        ),
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        builder: (context, railWidth, _) => TabbedPanel(
          railWidth: railWidth,
          tabTop: kSidebarHeaderHeight + selected * kGameTileHeight,
          tabHeight: kGameTileHeight,
          tabLeft: kSidebarTabLeft,
          rail: const ProfileSidebar(),
          panel: runtime.when(
            loading: () => const _Booting(),
            error: (e, _) => _BootError(message: '$e'),
            data: (_) => const TacticalPanel(),
          ),
        ),
      ),
    );
  }
}

class _Booting extends StatelessWidget {
  const _Booting();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2, color: AvaTheme.accent),
          ),
          const SizedBox(height: 14),
          Text('INITIALISING TACTICAL CORE',
              style: TextStyle(color: AvaTheme.textDim, letterSpacing: 2)),
        ],
      ),
    );
  }
}

class _BootError extends StatelessWidget {
  const _BootError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, color: AvaTheme.danger, size: 32),
          const SizedBox(height: 12),
          const Text('Boot failed', style: TextStyle(fontSize: 16)),
          const SizedBox(height: 8),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(color: AvaTheme.textDim)),
        ],
      ),
    );
  }
}
