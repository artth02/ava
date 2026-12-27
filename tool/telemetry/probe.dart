/// Read-only look at what the running game reports. Start Star Citizen, turn on
/// Game Telemetry in its options, then:
///
///   dart run tool/telemetry/probe.dart [--seconds=600] [--out=reports/telemetry_probe.json]
///       [--recent=reports/telemetry_recent_<time>.json]
///
/// It asks for the passphrase (hidden), or reads `AVA_SC_PASSPHRASE`. Ctrl+C
/// stops it and saves the report. Every change is also written, as it happens,
/// to `reports/telemetry_log_<time>.jsonl` (`--log=`). It never triggers an
/// action.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:grpc/grpc.dart';

import 'probe_core.dart';

Future<void> main(List<String> args) async {
  String? option(String name) =>
      args.where((a) => a.startsWith('--$name=')).map((a) => a.substring(name.length + 3)).firstOrNull;
  final seconds = int.tryParse(option('seconds') ?? '');
  final out = File(option('out') ?? 'reports/telemetry_probe.json');

  final passphrase = Platform.environment['AVA_SC_PASSPHRASE'] ?? _ask();
  if (passphrase.isEmpty) {
    stderr.writeln('No passphrase given.');
    exit(64);
  }

  final stop = Completer<void>();
  void finish() {
    if (!stop.isCompleted) stop.complete();
  }

  final interrupt = ProcessSignal.sigint.watch().listen((_) => finish());
  final timer = seconds == null ? null : Timer(Duration(seconds: seconds), finish);

  final stamp = DateTime.now().toIso8601String().replaceAll(RegExp(r'[-:]'), '').substring(0, 15);
  final log = File(option('log') ?? 'reports/telemetry_log_$stamp.jsonl');
  RandomAccessFile? changes;
  final session = ProbeSession()
    ..record = (line) {
      if (changes == null) {
        log.parent.createSync(recursive: true);
        changes = log.openSync(mode: FileMode.append);
        stdout.writeln('Saving every change to ${log.path}');
      }
      // Straight to the system, so a closed window loses nothing.
      changes!.writeStringSync('$line\n');
    };
  var code = 0;
  try {
    await runProbe(passphrase: passphrase, session: session, log: stdout.writeln, stop: stop.future);
  } on GrpcError catch (e) {
    stderr.writeln(explain(e));
    code = 1;
  } finally {
    timer?.cancel();
    await interrupt.cancel();
    changes?.closeSync();
  }
  if (session.frames > 0) {
    out.parent.createSync(recursive: true);
    out.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(session.report()));
    stdout.writeln('${session.frames} frames. Report: ${out.path}');
    if (!session.recent.isEmpty) {
      final recent = File(option('recent') ?? 'reports/telemetry_recent_$stamp.json');
      recent.parent.createSync(recursive: true);
      recent.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(session.recent.report()));
      stdout.writeln('The last $kRecentPerType of each thing the game sent: ${recent.path}');
    }
  }
  exitCode = code;
}

String _ask() {
  stdout.write('Passphrase from the game\'s options (hidden): ');
  stdin.echoMode = false;
  try {
    return (stdin.readLineSync() ?? '').trim();
  } finally {
    stdin.echoMode = true;
    stdout.writeln();
  }
}
