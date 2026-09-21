import 'dart:convert';
import 'dart:typed_data';

/// Renders a sentencepiece `bpe.model` (protobuf `ModelProto`) as the
/// `<piece> <score>` per-line vocab sherpa-onnx expects, in token-id order.
///
/// The sherpa transducer's hotword biasing needs `bpe.vocab`, which is not
/// published next to the model — it is derived from `bpe.model` after download.
String bpeVocabFromModel(List<int> b) {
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
