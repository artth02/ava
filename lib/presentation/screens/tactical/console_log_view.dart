import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/console_log.dart';
import '../../../core/trace/command_trace.dart';
import '../../../game/domain/entities/keybind.dart';
import '../../../game/presentation/widgets/keybind_chip.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../theme/ava_theme.dart';
import 'command_trace_dialog.dart';

/// Real-time console: STT text + pipeline status lines (spec §5).
class ConsoleLogView extends ConsumerStatefulWidget {
  const ConsoleLogView({super.key});

  @override
  ConsumerState<ConsoleLogView> createState() => _ConsoleLogViewState();
}

class _ConsoleLogViewState extends ConsumerState<ConsoleLogView> {
  final _scroll = ScrollController();
  final List<LogEntry> _entries = [];
  StreamSubscription<LogEntry>? _sub;

  @override
  void initState() {
    super.initState();
    final log = ref.read(consoleLogProvider);
    _entries.addAll(log.history);
    _sub = log.stream.listen((e) {
      if (!mounted) return;
      setState(() => _entries.add(e));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final verbose = ref.watch(consoleVerboseProvider);
    final visible = verbose
        ? _entries
        : [for (final e in _entries) if (e.kind.isLifecycle) e];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ConsoleBar(
          verbose: verbose,
          hidden: _entries.length - visible.length,
          onToggle: (v) => ref.read(consoleVerboseProvider.notifier).set(v),
        ),
        const Divider(height: 1),
        Expanded(
          child: visible.isEmpty
              ? Center(
                  child: Text(
                    _entries.isEmpty
                        ? l10n.consoleAwaiting
                        : l10n.consoleQuietHint,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AvaTheme.textDim, letterSpacing: 2),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  itemCount: visible.length,
                  itemBuilder: (_, i) => _Line(entry: visible[i]),
                ),
        ),
      ],
    );
  }
}

class _ConsoleBar extends StatelessWidget {
  const _ConsoleBar({
    required this.verbose,
    required this.hidden,
    required this.onToggle,
  });

  final bool verbose;
  final int hidden;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: Row(
        children: [
          if (!verbose && hidden > 0)
            Text(
              l10n.consoleHiddenCount(hidden),
              style: TextStyle(color: AvaTheme.textDim, fontSize: 10),
            ),
          const Spacer(),
          Text(l10n.consoleVerbose.toUpperCase(),
              style: TextStyle(
                  color: AvaTheme.textDim, fontSize: 10, letterSpacing: 1.5)),
          const SizedBox(width: 6),
          Switch(
            value: verbose,
            onChanged: onToggle,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.entry});

  final LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final (Color color, String tag) = switch (entry.kind) {
      LogKind.info => (AvaTheme.textDim, 'INFO'),
      LogKind.success => (AvaTheme.ok, ' OK '),
      LogKind.warning => (AvaTheme.warn, 'WARN'),
      LogKind.error => (AvaTheme.danger, 'ERR '),
      LogKind.transcript => (AvaTheme.accent, 'STT '),
      LogKind.intent => (const Color(0xFFB98BE0), 'LLM '),
      LogKind.keybind => (const Color(0xFF8BB7E0), 'BIND'),
      LogKind.inject => (AvaTheme.ok, 'INJ '),
      LogKind.commandRun => (AvaTheme.accent, 'CMD '),
    };
    final t = entry.time;
    String p2(int n) => n.toString().padLeft(2, '0');
    final ts = '${t.year}-${p2(t.month)}-${p2(t.day)} '
        '${p2(t.hour)}:${p2(t.minute)}:${p2(t.second)}.'
        '${t.millisecond.toString().padLeft(3, '0')}';

    Keybind? chipKeybind;
    CommandTrace? detailsTrace;
    var notPressed = const <Keybind>[];
    if (entry.kind == LogKind.keybind && entry.data is Keybind) {
      chipKeybind = entry.data as Keybind;
    } else if (entry.kind == LogKind.commandRun) {
      // A pressed key already has its own [BIND] line, so the chip here is
      // only for keys a recognised command would have pressed but did not.
      if (entry.data
          case (
            trace: final CommandTrace trace,
            keybind: Keybind? _,
            notPressed: final List<Keybind> keys,
          )) {
        detailsTrace = trace;
        notPressed = keys;
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: DefaultTextStyle(
        style: const TextStyle(
            fontFamily: AvaTheme.fontFamily, fontSize: 12, height: 1.3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$ts ',
                style: TextStyle(
                  color: AvaTheme.textDim,
                  fontFeatures: const [FontFeature.tabularFigures()],
                )),
            Text('[$tag] ', style: TextStyle(color: color)),
            Expanded(child: SelectableText(entry.message)),
            if (chipKeybind != null) ...[
              const SizedBox(width: 8),
              KeybindChip(bind: chipKeybind),
            ],
            if (notPressed.isNotEmpty) ...[
              const SizedBox(width: 8),
              // Wraps rather than overflows: a macro adds several chords.
              Flexible(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(l10n.commandNotPressed.toUpperCase(),
                        style: TextStyle(
                            color: AvaTheme.textDim,
                            fontSize: 10,
                            letterSpacing: 1)),
                    for (final key in notPressed)
                      KeybindChip(bind: key, muted: true),
                  ],
                ),
              ),
            ],
            if (detailsTrace != null) ...[
              const SizedBox(width: 8),
              InkWell(
                mouseCursor: AvaTheme.clickable,
                onTap: () => showCommandTraceDialog(context, detailsTrace!),
                child: Text(l10n.logsDetails.toUpperCase(),
                    style: TextStyle(
                        color: AvaTheme.accent, fontSize: 10, letterSpacing: 1)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
