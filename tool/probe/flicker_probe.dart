// Bisect probe for "other windows flicker while A.V.A is focused".
//
// A bare Flutter window with none of A.V.A's code in it. Run one mode at a time,
// click into the window so it is focused, and watch your other windows:
//
//   flutter run -d windows -t tool/probe/flicker_probe.dart --dart-define=PROBE=plain
//   flutter run -d windows -t tool/probe/flicker_probe.dart --dart-define=PROBE=manager
//   flutter run -d windows -t tool/probe/flicker_probe.dart --dart-define=PROBE=animated
//
//   plain     static window — the Flutter engine + your display stack, nothing else
//   manager   plain + the same window_manager setup lib/main.dart does
//   animated  plain + a widget that animates forever (a steady stream of frames)
//
// The first mode that flickers tells where the cause is (see the notes in the
// project history): `plain` flickering means it is not A.V.A's code at all.
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

const _mode = String.fromEnvironment('PROBE', defaultValue: 'plain');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (_mode == 'manager') {
    // Exactly what lib/main.dart sets up on desktop.
    await windowManager.ensureInitialized();
    await windowManager.setTitle('');
    await windowManager.setMinimumSize(const Size(940, 600));
    await windowManager.setPreventClose(true);
    windowManager.addListener(_CloseNow());
  }

  runApp(const _Probe());
}

/// prevent-close is on in `manager` mode (as in the app), so close for real.
class _CloseNow with WindowListener {
  @override
  void onWindowClose() => windowManager.destroy();
}

class _Probe extends StatelessWidget {
  const _Probe();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('flicker probe: $_mode',
                  style: Theme.of(context)
                      .textTheme
                      .headlineMedium
                      ?.copyWith(color: Colors.white)),
              const SizedBox(height: 12),
              const Text('Click this window, then watch your other windows.'),
              if (_mode == 'animated') ...[
                const SizedBox(height: 24),
                const CircularProgressIndicator(), // never stops animating
              ],
            ],
          ),
        ),
      ),
    );
  }
}
