import 'dart:async';
import 'dart:collection';

/// Category of a console line — drives colour / icon in the Tactical Panel.
enum LogKind {
  info,
  success,
  warning,
  error,
  transcript, // Layer 1 STT text
  intent, // Layer 2 parsed JSON
  keybind, // Layer 3 match
  inject, // Layer 4/5 OS injection
  commandRun, // one full command attempt — friendly summary + trace
  loreReply; // one lore question/answer turn — friendly summary + trace

  /// Shown when the console is in non-verbose mode: the command-pipeline
  /// lifecycle (ask → parse → match → inject → result) plus hard errors.
  /// Operational chatter ([info], [warning]) is verbose-only.
  bool get isLifecycle => switch (this) {
        LogKind.info || LogKind.warning => false,
        _ => true,
      };
}

class LogEntry {
  LogEntry(this.kind, this.message, {this.data}) : time = DateTime.now();

  final DateTime time;
  final LogKind kind;
  final String message;

  /// Optional structured payload a UI layer can cast (e.g. a `Keybind` for
  /// [LogKind.keybind]/[LogKind.commandRun], a `CommandTrace` for
  /// [LogKind.commandRun]). Left untyped so this generic `core` file never
  /// imports a domain/game type — see `lib/core/trace/command_trace.dart`.
  final Object? data;
}

/// Process-wide sink for the real-time console (spec §5).
///
/// Broadcast stream + bounded ring buffer so late UI subscribers still see
/// recent history. Not a singleton — provided via Riverpod so tests get a
/// fresh instance.
class ConsoleLog {
  ConsoleLog({this.maxBuffer = 500});

  final int maxBuffer;
  final _controller = StreamController<LogEntry>.broadcast();
  final Queue<LogEntry> _buffer = Queue<LogEntry>();

  Stream<LogEntry> get stream => _controller.stream;
  List<LogEntry> get history => List<LogEntry>.unmodifiable(_buffer);

  void add(LogKind kind, String message, {Object? data}) {
    final entry = LogEntry(kind, message, data: data);
    _buffer.addLast(entry);
    while (_buffer.length > maxBuffer) {
      _buffer.removeFirst();
    }
    if (!_controller.isClosed) _controller.add(entry);
  }

  void info(String m) => add(LogKind.info, m);
  void success(String m) => add(LogKind.success, m);
  void warning(String m) => add(LogKind.warning, m);
  void error(String m) => add(LogKind.error, m);
  void transcript(String m) => add(LogKind.transcript, m);
  void intent(String m) => add(LogKind.intent, m);
  void keybind(String m, {Object? data}) => add(LogKind.keybind, m, data: data);
  void inject(String m) => add(LogKind.inject, m);
  void commandRun(String m, {Object? data}) =>
      add(LogKind.commandRun, m, data: data);
  void loreReply(String m, {Object? data}) => add(LogKind.loreReply, m, data: data);

  Future<void> dispose() => _controller.close();
}
