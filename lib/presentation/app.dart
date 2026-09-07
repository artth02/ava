import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'providers/voice_providers.dart';
import 'screens/shell/home_shell.dart';
import 'theme/ava_theme.dart';

class AvaApp extends ConsumerWidget {
  const AvaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'A.V.A',
      debugShowCheckedModeBanner: false,
      theme: AvaTheme.build(),
      locale: ref.watch(uiLocaleProvider),
      supportedLocales: AppL10n.supportedLocales,
      localizationsDelegates: const [
        AppL10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const HomeShell(),
    );
  }
}
