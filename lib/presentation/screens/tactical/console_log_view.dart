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
import '../../widgets/smooth_scroll.dart';
import 'details_dialog.dart';
import 'lore_details.dart' show loreOutcomeText;

/// The Logs section: the log as **turns** — a command or a question with the
/// pipeline lines that led to it folded under it — on a timeline (time and a
/// status dot in a gutter), filtered (all, commands, questions, errors) and
/// searched from the bar on top. A row opens its lines in place; DETAILS
/// opens the DETAILS modal. Verbose adds the operational chatter.
class ConsoleLogView extends ConsumerStatefulWidget {
  const ConsoleLogView({super.key});

  @override
  ConsumerState<ConsoleLogView> createState() => _ConsoleLogViewState();
}

enum LogFilter { all, commands, questions, errors }

class _ConsoleLogViewState extends ConsumerState<ConsoleLogView> {
  final _scroll = SmoothScrollController();
  final _search = TextEditingController();
  final List<LogEntry> _entries = [];
  StreamSubscription<LogEntry>? _sub;
  LogFilter _filter = LogFilter.all;

  @override
  void initState() {
    super.initState();
    final log = ref.read(consoleLogProvider);
    _entries.addAll(log.history);
    _sub = log.stream.listen((e) {
      if (!mounted) return;
      setState(() => _entries.add(e));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });
    });
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _sub?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  bool _passes(LogTurn t) {
    final ok = switch (_filter) {
      LogFilter.all => true,
      LogFilter.commands => t.head.kind == LogKind.commandRun,
      LogFilter.questions => t.head.kind == LogKind.loreReply,
      LogFilter.errors =>
        t.head.kind == LogKind.error || t.head.kind == LogKind.warning,
    };
    if (!ok) return false;
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return t.head.message.toLowerCase().contains(q) ||
        t.lines.any((l) => l.message.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final verbose = ref.watch(consoleVerboseProvider);
    final shown = verbose
        ? _entries
        : [for (final e in _entries) if (e.kind.isLifecycle) e];
    final turns = groupLogTurns(shown).where(_passes).toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _kMaxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _LogsBar(
              filter: _filter,
              onFilter: (f) => setState(() => _filter = f),
              search: _search,
              verbose: verbose,
              hidden: _entries.length - shown.length,
              onVerbose: (v) => ref.read(consoleVerboseProvider.notifier).set(v),
            ),
            Expanded(
              child: turns.isEmpty
                  ? Center(
                      child: Text(
                        _entries.isEmpty ? l10n.consoleAwaiting : l10n.consoleQuietHint,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AvaTheme.textDim, letterSpacing: 2),
                      ),
                    )
                  : ListView.builder(
                      controller: _scroll,
                      padding: EdgeInsets.fromLTRB(
                          16, 8, 16, 10 + MediaQuery.paddingOf(context).bottom),
                      itemCount: turns.length,
                      itemBuilder: (_, i) =>
                          _TurnRow(key: ObjectKey(turns[i].head), turn: turns[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

const double _kMaxWidth = 1140;

/// One row of the Logs: a command or lore turn with the pipeline lines that
/// led to it, or a line on its own (a server message, an error).
class LogTurn {
  LogTurn(this.head, [this.lines = const []]);

  final LogEntry head;
  final List<LogEntry> lines;
}

/// How long the pipeline lines before a command or an answer stay waiting
/// for it: older ones (an utterance that led nowhere) stand alone.
const Duration kLogTurnWindow = Duration(seconds: 15);

bool _isPipelineLine(LogEntry e) => switch (e.kind) {
      LogKind.transcript => !e.message.startsWith('Ignored'),
      LogKind.intent || LogKind.keybind || LogKind.inject => true,
      LogKind.success => e.message.startsWith('Executed'),
      _ => false,
    };

/// [entries] (oldest first) as turns: each command or lore reply takes the
/// pipeline lines (heard, parsed, matched, injected) logged since the last
/// one, within [kLogTurnWindow]; everything else is a turn of its own.
/// Oldest first.
List<LogTurn> groupLogTurns(List<LogEntry> entries) {
  final turns = <LogTurn>[];
  var pending = <LogEntry>[];
  void flush() {
    turns.addAll([for (final e in pending) LogTurn(e)]);
    pending = [];
  }

  for (final e in entries) {
    if (e.kind == LogKind.commandRun || e.kind == LogKind.loreReply) {
      if (pending.isNotEmpty && e.time.difference(pending.first.time) > kLogTurnWindow) {
        flush();
      }
      turns.add(LogTurn(e, pending));
      pending = [];
    } else if (_isPipelineLine(e)) {
      if (pending.isNotEmpty && e.time.difference(pending.first.time) > kLogTurnWindow) {
        flush();
      }
      pending.add(e);
    } else {
      turns.add(LogTurn(e));
    }
  }
  flush();
  // Lines flushed late belong where they happened.
  turns.sort((a, b) => _start(a).compareTo(_start(b)));
  return turns;
}

DateTime _start(LogTurn t) => t.lines.isEmpty ? t.head.time : t.lines.first.time;

class _LogsBar extends StatelessWidget {
  const _LogsBar({
    required this.filter,
    required this.onFilter,
    required this.search,
    required this.verbose,
    required this.hidden,
    required this.onVerbose,
  });

  final LogFilter filter;
  final ValueChanged<LogFilter> onFilter;
  final TextEditingController search;
  final bool verbose;
  final int hidden;
  final ValueChanged<bool> onVerbose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    String label(LogFilter f) => switch (f) {
          LogFilter.all => l10n.logsFilterAll,
          LogFilter.commands => l10n.logsFilterCommands,
          LogFilter.questions => l10n.logsFilterQuestions,
          LogFilter.errors => l10n.logsFilterErrors,
        };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: Row(
        children: [
          // A narrow window scrolls the filters rather than overflowing.
          Flexible(
            flex: 2,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in LogFilter.values) ...[
                    _FilterChip(
                      label: label(f),
                      selected: f == filter,
                      onTap: () => onFilter(f),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 3,
            child: SizedBox(
              height: 34,
              child: TextField(
                controller: search,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: l10n.logsSearch,
                  isDense: true,
                  prefixIcon: Icon(Icons.search_rounded, size: 16, color: AvaTheme.textDim),
                  prefixIconConstraints: const BoxConstraints(minWidth: 32),
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (!verbose && hidden > 0) ...[
            Flexible(
              child: Text(l10n.consoleHiddenCount(hidden),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 10)),
            ),
            const SizedBox(width: 10),
          ],
          Text(l10n.consoleVerbose.toUpperCase(),
              style: TextStyle(color: AvaTheme.textDim, fontSize: 10, letterSpacing: 1.5)),
          const SizedBox(width: 6),
          Switch(
            value: verbose,
            onChanged: onVerbose,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        mouseCursor: AvaTheme.clickable,
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: selected ? AvaTheme.accent.withValues(alpha: 0.12) : null,
            border: Border.all(
                color: selected
                    ? AvaTheme.accent.withValues(alpha: 0.6)
                    : AvaTheme.textDim.withValues(alpha: 0.25)),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12, color: selected ? AvaTheme.accent : AvaTheme.textDim)),
        ),
      ),
    );
  }
}

const _kLore = Color(0xFFB98BE0);

(Color, String) _tagOf(LogKind kind) => switch (kind) {
      LogKind.info => (AvaTheme.textDim, 'INFO'),
      LogKind.success => (AvaTheme.ok, 'OK'),
      LogKind.warning => (AvaTheme.warn, 'WARN'),
      LogKind.error => (AvaTheme.danger, 'ERR'),
      LogKind.transcript => (AvaTheme.accent, 'STT'),
      LogKind.intent => (_kLore, 'LLM'),
      LogKind.keybind => (const Color(0xFF8BB7E0), 'BIND'),
      LogKind.inject => (AvaTheme.ok, 'INJ'),
      LogKind.commandRun => (AvaTheme.accent, 'CMD'),
      LogKind.loreReply => (_kLore, 'LORE'),
    };

String _clock(DateTime t) {
  String p2(int n) => n.toString().padLeft(2, '0');
  return '${p2(t.hour)}:${p2(t.minute)}:${p2(t.second)}';
}

const double _kTimeWidth = 70;
const double _kDotColumn = 28;
const _kMono = [FontFeature.tabularFigures()];

class _TurnRow extends StatefulWidget {
  const _TurnRow({super.key, required this.turn});

  final LogTurn turn;

  @override
  State<_TurnRow> createState() => _TurnRowState();
}

class _TurnRowState extends State<_TurnRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final head = widget.turn.head;

    // What the row says, by kind.
    CommandTrace? trace;
    var notPressed = const <Keybind>[];
    Keybind? keybind;
    LoreReply? reply;
    if (head.data
        case (
          trace: final CommandTrace t,
          keybind: final Keybind? k,
          notPressed: final List<Keybind> keys,
        )) {
      trace = t;
      keybind = k;
      notPressed = keys;
    } else if (head.data is LoreReply) {
      reply = head.data as LoreReply;
    }

    final Color color;
    final String badge;
    String? outcome;
    String? ms;
    VoidCallback? details;
    if (head.kind == LogKind.commandRun) {
      final status = trace == null ? null : commandStatusFromTrace(l10n, trace);
      color = status?.color ?? AvaTheme.textDim;
      badge = l10n.detailsKindCommand;
      outcome = status?.text;
      if (trace != null) {
        final t = trace;
        ms = '${t.totalMs} ms';
        details = () => showCommandDetails(context,
            label: head.message,
            trace: t,
            status: status,
            keys: [?keybind],
            notPressed: notPressed);
      }
    } else if (head.kind == LogKind.loreReply) {
      color = _kLore;
      badge = l10n.detailsKindQuestion;
      if (reply != null) {
        final r = reply;
        outcome = loreOutcomeText(l10n, r.outcome);
        ms = '${r.latency.inMilliseconds} ms';
        details = () => showLoreDetails(context, question: head.message, reply: r, at: head.time);
      }
    } else {
      (color, badge) = _tagOf(head.kind);
    }
    final lines = widget.turn.lines;
    final canOpen = lines.isNotEmpty || notPressed.isNotEmpty;
    final dim = !head.kind.isLifecycle;

    return Opacity(
      opacity: dim ? 0.65 : 1,
      child: Stack(
        children: [
          // The timeline, joined from row to row.
          Positioned(
            left: _kTimeWidth + _kDotColumn / 2 - 0.5,
            top: 0,
            bottom: 0,
            width: 1,
            child: ColoredBox(color: AvaTheme.textDim.withValues(alpha: 0.3)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                mouseCursor: canOpen ? AvaTheme.clickable : MouseCursor.defer,
                borderRadius: BorderRadius.circular(8),
                onTap: canOpen ? () => setState(() => _open = !_open) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: _kTimeWidth,
                        child: Text(_clock(head.time),
                            textAlign: TextAlign.right,
                            style: TextStyle(
                                color: AvaTheme.textDim, fontSize: 11, fontFeatures: _kMono)),
                      ),
                      SizedBox(
                        width: _kDotColumn,
                        child: Center(
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                          ),
                        ),
                      ),
                      Container(
                        constraints: const BoxConstraints(minWidth: 76),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(badge.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: color,
                                fontSize: 9.5,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: head.message),
                            if (outcome != null)
                              TextSpan(
                                  text: '   $outcome',
                                  style: TextStyle(color: color, fontSize: 12)),
                          ]),
                          maxLines: _open ? null : 1,
                          overflow: _open ? null : TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ),
                      if (ms != null) ...[
                        const SizedBox(width: 12),
                        Text(ms,
                            style: TextStyle(
                                color: AvaTheme.textDim, fontSize: 11, fontFeatures: _kMono)),
                      ],
                      if (details != null) ...[
                        const SizedBox(width: 12),
                        InkWell(
                          mouseCursor: AvaTheme.clickable,
                          onTap: details,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(l10n.logsDetails.toUpperCase(),
                                style: TextStyle(
                                    color: AvaTheme.accent, fontSize: 10.5, letterSpacing: 1)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (_open)
                Padding(
                  padding: const EdgeInsets.only(
                      left: _kTimeWidth + _kDotColumn + 14, bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                    decoration: BoxDecoration(
                      border: Border(
                          left: BorderSide(color: AvaTheme.textDim.withValues(alpha: 0.35))),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final line in lines) _RawLine(line),
                        if (notPressed.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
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
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One pipeline line under its turn: its tag, the message, and the key
/// chip of a matched binding.
class _RawLine extends StatelessWidget {
  const _RawLine(this.entry);

  final LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final (color, tag) = _tagOf(entry.kind);
    final bind = entry.kind == LogKind.keybind && entry.data is Keybind
        ? entry.data as Keybind
        : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(tag, style: TextStyle(color: color, fontSize: 11, letterSpacing: 0.5)),
          ),
          Flexible(
            child: SelectableText(entry.message,
                style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
          ),
          if (bind != null) ...[
            const SizedBox(width: 8),
            KeybindChip(bind: bind),
          ],
        ],
      ),
    );
  }
}
