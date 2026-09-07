import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/console_log.dart';
import '../../providers/app_providers.dart';
import '../../theme/ava_theme.dart';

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
    if (_entries.isEmpty) {
      return Center(
        child: Text('AWAITING COMMAND',
            style: TextStyle(color: AvaTheme.textDim, letterSpacing: 2)),
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      itemCount: _entries.length,
      itemBuilder: (_, i) => _Line(entry: _entries[i]),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.entry});

  final LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final (Color color, String tag) = switch (entry.kind) {
      LogKind.info => (AvaTheme.textDim, 'INFO'),
      LogKind.success => (AvaTheme.ok, ' OK '),
      LogKind.warning => (AvaTheme.warn, 'WARN'),
      LogKind.error => (AvaTheme.danger, 'ERR '),
      LogKind.transcript => (AvaTheme.accent, 'STT '),
      LogKind.intent => (const Color(0xFFB98BE0), 'LLM '),
      LogKind.keybind => (const Color(0xFF8BB7E0), 'BIND'),
      LogKind.inject => (AvaTheme.ok, 'INJ '),
    };
    final t = entry.time;
    final ts =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: DefaultTextStyle(
        style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$ts ', style: TextStyle(color: AvaTheme.textDim)),
            Text('[$tag] ', style: TextStyle(color: color)),
            Expanded(child: SelectableText(entry.message)),
          ],
        ),
      ),
    );
  }
}
