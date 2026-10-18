import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/console_log.dart';
import '../../../core/trace/command_trace.dart';
import '../../../game/domain/entities/keybind.dart';
import '../../../game/domain/lore/lore_reply.dart';
import '../../../game/presentation/widgets/keybind_chip.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../theme/ava_theme.dart';
import 'command_trace_dialog.dart';
import 'lore_trace_dialog.dart';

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
    final tagWidth = _tagColumnWidth(context);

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
                  padding: EdgeInsets.fromLTRB(
                      16, 10, 16, 10 + MediaQuery.paddingOf(context).bottom),
                  itemCount: visible.length,
                  itemBuilder: (_, i) =>
                      _Line(entry: visible[i], tagWidth: tagWidth),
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

// Widest the "not pressed" chord group grows before it wraps onto a second row.
const _kNotPressedMaxWidth = 240.0;

const _kLineStyle =
    TextStyle(fontFamily: AvaTheme.fontFamily, fontSize: 12, height: 1.3);

(Color, String) _tagOf(LogKind kind) => switch (kind) {
      LogKind.info => (AvaTheme.textDim, 'INFO'),
      LogKind.success => (AvaTheme.ok, 'OK'),
      LogKind.warning => (AvaTheme.warn, 'WARN'),
      LogKind.error => (AvaTheme.danger, 'ERR'),
      LogKind.transcript => (AvaTheme.accent, 'STT'),
      LogKind.intent => (const Color(0xFFB98BE0), 'LLM'),
      LogKind.keybind => (const Color(0xFF8BB7E0), 'BIND'),
      LogKind.inject => (AvaTheme.ok, 'INJ'),
      LogKind.commandRun => (AvaTheme.accent, 'CMD'),
      LogKind.loreReply => (const Color(0xFFB98BE0), 'LORE'),
    };

/// Width of the widest `[TAG]`, measured in the line's own (proportional) font.
/// Padding the tags with spaces does not line the messages up in such a font —
/// a space is narrower than a capital — so every tag gets a column this wide.
double _tagColumnWidth(BuildContext context) {
  final scaler = MediaQuery.textScalerOf(context);
  var widest = 0.0;
  for (final kind in LogKind.values) {
    final painter = TextPainter(
      text: TextSpan(text: '[${_tagOf(kind).$2}]', style: _kLineStyle),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    if (painter.width > widest) widest = painter.width;
    painter.dispose();
  }
  return widest.ceilToDouble();
}

class _Line extends StatelessWidget {
  const _Line({required this.entry, required this.tagWidth});

  final LogEntry entry;
  final double tagWidth;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final (Color color, String tag) = _tagOf(entry.kind);
    final t = entry.time;
    String p2(int n) => n.toString().padLeft(2, '0');
    final ts = '${t.year}-${p2(t.month)}-${p2(t.day)} '
        '${p2(t.hour)}:${p2(t.minute)}:${p2(t.second)}.'
        '${t.millisecond.toString().padLeft(3, '0')}';

    Keybind? chipKeybind;
    CommandTrace? detailsTrace;
    LoreReply? loreDetails;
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
    } else if (entry.kind == LogKind.loreReply && entry.data is LoreReply) {
      loreDetails = entry.data as LoreReply;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: DefaultTextStyle(
        style: _kLineStyle,
        // The chips and DETAILS are centred on the whole line; the timestamp, tag
        // and message stay together, top-aligned, so a wrapped message keeps its
        // timestamp on the first line.
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$ts ',
                      style: TextStyle(
                        color: AvaTheme.textDim,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      )),
                  SizedBox(
                    width: tagWidth,
                    child: Text('[$tag]',
                        textAlign: TextAlign.center,
                        softWrap: false,
                        style: TextStyle(color: color)),
                  ),
                  const SizedBox(width: 6),
                  Expanded(child: SelectableText(entry.message)),
                ],
              ),
            ),
            if (chipKeybind != null) ...[
              const SizedBox(width: 8),
              KeybindChip(bind: chipKeybind),
            ],
            if (notPressed.isNotEmpty) ...[
              const SizedBox(width: 8),
              // Wraps rather than overflows: a macro adds several chords. Not a
              // flexible child: that would split the row's spare width with the
              // message, halving it and leaving the chips (and DETAILS) floating
              // mid-row instead of at the right edge.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _kNotPressedMaxWidth),
                child: Wrap(
                  alignment: WrapAlignment.end,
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
            if (loreDetails != null) ...[
              const SizedBox(width: 8),
              InkWell(
                mouseCursor: AvaTheme.clickable,
                onTap: () =>
                    showLoreTraceDialog(context, entry.message, loreDetails!),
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
