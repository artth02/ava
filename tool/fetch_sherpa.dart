// Fetches the sherpa-onnx offline Zipformer transducer (English), lays it out
// where A.V.A looks for it, and derives `bpe.vocab` from `bpe.model` so the
// hotword-biased `modified_beam_search` path works.
//
//   dart run tool/fetch_sherpa.dart [target-dir]
//
// With no argument the files land in the app-support folder the app scans:
//   Windows : %APPDATA%\com.ava\ava\sherpa\transducer
//   macOS   : ~/Library/Application Support/com.ava.ava/sherpa/transducer
//   Linux   : ${XDG_DATA_HOME:-~/.local/share}/ava/sherpa/transducer
//
// Only int8 weights are pulled (≈100 MB total), not the fp32 originals.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

const _repo =
    'https://huggingface.co/csukuangfj/sherpa-onnx-zipformer-en-2023-04-01'
    '/resolve/main';

/// (local name the app expects) → remote candidates, most-preferred first.
const _weights = <String, List<String>>{
  'encoder.int8.onnx': ['encoder-epoch-99-avg-1.int8.onnx'],
  'decoder.int8.onnx': ['decoder-epoch-99-avg-1.int8.onnx'],
  'joiner.int8.onnx': ['joiner-epoch-99-avg-1.int8.onnx'],
};
const _plain = <String>['tokens.txt', 'bpe.model'];

Future<void> main(List<String> args) async {
  final dir = Directory(args.isNotEmpty ? args.first : _defaultDir());
  dir.createSync(recursive: true);
  stdout.writeln('target: ${dir.path}');

  final client = http.Client();
  try {
    for (final entry in _weights.entries) {
      await _download(client, dir, entry.key, entry.value);
    }
    for (final name in _plain) {
      await _download(client, dir, name, [name], optional: name == 'bpe.model');
    }
  } finally {
    client.close();
  }

  final bpeModel = File(p.join(dir.path, 'bpe.model'));
  final bpeVocab = File(p.join(dir.path, 'bpe.vocab'));
  if (bpeModel.existsSync()) {
    bpeVocab.writeAsStringSync(_bpeVocab(bpeModel.readAsBytesSync()));
    stdout.writeln('wrote bpe.vocab (${bpeVocab.lengthSync()} bytes)');
  } else {
    stdout.writeln('! bpe.model missing — hotword biasing will stay off');
  }

  final missing = ['encoder.int8.onnx', 'decoder.int8.onnx', 'joiner.int8.onnx',
    'tokens.txt']
      .where((n) => !File(p.join(dir.path, n)).existsSync())
      .toList();
  if (missing.isNotEmpty) {
    stderr.writeln('incomplete — missing: ${missing.join(', ')}');
    exit(1);
  }
  stdout.writeln('done. Select "transducer" in Voice ▸ Speech model and restart.');
}

String _defaultDir() {
  if (Platform.isWindows) {
    return p.join(Platform.environment['APPDATA']!, 'com.ava', 'ava', 'sherpa',
        'transducer');
  }
  final home = Platform.environment['HOME']!;
  if (Platform.isMacOS) {
    return p.join(home, 'Library', 'Application Support', 'com.ava.ava',
        'sherpa', 'transducer');
  }
  final xdg = Platform.environment['XDG_DATA_HOME'];
  return p.join(xdg == null || xdg.isEmpty ? p.join(home, '.local', 'share') : xdg,
      'ava', 'sherpa', 'transducer');
}

Future<void> _download(
  http.Client client,
  Directory dir,
  String local,
  List<String> remotes, {
  bool optional = false,
}) async {
  final target = File(p.join(dir.path, local));
  if (target.existsSync() && target.lengthSync() > 0) {
    stdout.writeln('· $local (present)');
    return;
  }
  for (final remote in remotes) {
    final uri = Uri.parse('$_repo/$remote?download=true');
    final res = await client.get(uri);
    if (res.statusCode == 200) {
      target.writeAsBytesSync(res.bodyBytes);
      stdout.writeln('↓ $local  (${_mb(res.bodyBytes.length)})');
      return;
    }
    if (res.statusCode != 404) {
      throw HttpException('GET $uri → ${res.statusCode}');
    }
  }
  if (optional) {
    stdout.writeln('· $local (not published — skipped)');
    return;
  }
  throw HttpException('none of $remotes found under $_repo');
}

String _mb(int bytes) => '${(bytes / 1048576).toStringAsFixed(1)} MB';

/// Renders a sentencepiece `bpe.model` (protobuf `ModelProto`) as the
/// `<piece> <score>` per-line vocab sherpa-onnx expects, in token-id order.
String _bpeVocab(List<int> b) {
  var i = 0;

  int varint() {
    var shift = 0, result = 0;
    while (true) {
      final byte = b[i++];
      result |= (byte & 0x7f) << shift;
      if (byte & 0x80 == 0) return result;
      shift += 7;
    }
  }

  void skip(int wire) {
    switch (wire) {
      case 0:
        varint();
      case 1:
        i += 8;
      case 2:
        final len = varint();
        i += len;
      case 5:
        i += 4;
      default:
        throw FormatException('bad wire type $wire at $i');
    }
  }

  final out = StringBuffer();
  while (i < b.length) {
    final tag = varint();
    final field = tag >> 3, wire = tag & 7;
    if (field != 1 || wire != 2) {
      skip(wire);
      continue;
    }
    final subLen = varint(); // length of one SentencePiece submessage
    final end = i + subLen;
    var piece = '';
    var score = 0.0;
    while (i < end) {
      final t = varint();
      final f = t >> 3, w = t & 7;
      if (f == 1 && w == 2) {
        final len = varint();
        piece = utf8.decode(b.sublist(i, i + len));
        i += len;
      } else if (f == 2 && w == 5) {
        score = ByteData.sublistView(Uint8List.fromList(b.sublist(i, i + 4)))
            .getFloat32(0, Endian.little);
        i += 4;
      } else {
        skip(w);
      }
    }
    out.writeln('$piece $score');
  }
  return out.toString();
}
