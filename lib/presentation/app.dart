import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'screens/shell/home_shell.dart';
import 'theme/ava_theme.dart';

/// Flipped true the moment a window close begins, so [AvaApp] can paint a
/// "shutting down" scrim over the frozen UI while the engines are reaped
/// (see `_ShutdownGuard` in main.dart). A plain notifier, not a provider, so it
/// outlives `ProviderContainer.dispose()`.
final shuttingDown = ValueNotifier<bool>(false);

class AvaApp extends ConsumerWidget {
  const AvaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'A.V.A',
      debugShowCheckedModeBanner: false,
      theme: AvaTheme.build(),
      supportedLocales: AppL10n.supportedLocales,
      localizationsDelegates: const [
        AppL10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Stack(
        children: [
          child ?? const SizedBox.shrink(),
          ValueListenableBuilder<bool>(
            valueListenable: shuttingDown,
            builder: (context, closing, _) =>
                closing ? const ShutdownOverlay() : const SizedBox.shrink(),
          ),
        ],
      ),
      home: const HomeShell(),
    );
  }
}

/// Full-screen scrim shown while the window is closing and the local engines
/// are being reaped (see `_ShutdownGuard` in main.dart). Styled after
/// `_Booting` in home_shell.dart.
class ShutdownOverlay extends StatelessWidget {
  const ShutdownOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return AbsorbPointer(
      child: ColoredBox(
        color: AvaTheme.bg.withValues(alpha: 0.92),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AvaTheme.accent),
              ),
              const SizedBox(height: 14),
              Text('SHUTTING DOWN A.V.A',
                  style: TextStyle(color: AvaTheme.textDim, letterSpacing: 2)),
            ],
          ),
        ),
      ),
    );
  }
}
