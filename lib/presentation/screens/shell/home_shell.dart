import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../theme/ava_theme.dart';
import '../tactical/tactical_panel.dart';
import 'profile_sidebar.dart';

/// Root layout (spec §5): left profile rail + right tactical panel.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  static const _expandedWidth = 232.0;
  static const _collapsedWidth = 72.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runtime = ref.watch(runtimeProvider);
    final collapsed = ref.watch(sidebarCollapsedProvider);

    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: collapsed ? _collapsedWidth : _expandedWidth,
            child: const ProfileSidebar(),
          ),
          VerticalDivider(width: 1, color: AvaTheme.dividerLow),
          Expanded(
            child: runtime.when(
              loading: () => const _Booting(),
              error: (e, _) => _BootError(message: '$e'),
              data: (_) => const TacticalPanel(),
            ),
          ),
        ],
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
