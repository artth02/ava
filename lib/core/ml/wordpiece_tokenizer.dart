import 'dart:io';

/// Token ids for one encoded sequence, ready to feed a BERT-family ONNX model.
class TokenizedInput {
  const TokenizedInput({
    required this.inputIds,
    required this.attentionMask,
    required this.tokenTypeIds,
  });

  final List<int> inputIds;
  final List<int> attentionMask;
  final List<int> tokenTypeIds;

  int get length => inputIds.length;
}

/// BERT-style WordPiece tokenizer (greedy longest-match-first), enough to feed
/// `all-MiniLM-L6-v2` and other `bert-base-uncased`-vocab sentence encoders.
///
/// Lowercases and splits off punctuation as its own tokens (no accent
/// stripping — English-only app, per CLAUDE.md). Unknown pieces map to
/// `[UNK]`; special-token ids are looked up by string in the loaded vocab
/// rather than hardcoded, so a vocab missing one fails loud instead of
/// silently tokenizing with the wrong id.
class WordPieceTokenizer {
  WordPieceTokenizer._(this._vocab, this._maxWordChars)
      : clsId = _require(_vocab, '[CLS]'),
        sepId = _require(_vocab, '[SEP]'),
        unkId = _require(_vocab, '[UNK]');

  final Map<String, int> _vocab;
  final int _maxWordChars;

  final int clsId;
  final int sepId;
  final int unkId;

  static int _require(Map<String, int> vocab, String token) {
    final id = vocab[token];
    if (id == null) {
      throw FormatException('vocab.txt is missing the special token $token');
    }
    return id;
  }

  /// Loads `vocab.txt` (one token per line, id == line number).
  static Future<WordPieceTokenizer> loadFromFile(
    String vocabPath, {
    int maxWordChars = 100,
  }) async {
    final lines = await File(vocabPath).readAsLines();
    if (lines.isEmpty) {
      throw FormatException('vocab.txt at $vocabPath is empty');
    }
    final vocab = <String, int>{};
    for (var i = 0; i < lines.length; i++) {
      final token = lines[i].trim();
      if (token.isEmpty) continue;
      vocab[token] = i;
    }
    return WordPieceTokenizer._(vocab, maxWordChars);
  }

  /// Encodes [text] as `[CLS] wordpieces... [SEP]`, truncated so the whole
  /// sequence (including CLS/SEP) fits within [maxSequenceLength].
  TokenizedInput encode(String text, {int maxSequenceLength = 128}) {
    final words = _basicTokenize(text);
    final pieceIds = <int>[];
    for (final word in words) {
      pieceIds.addAll(_wordPieceIds(word));
    }

    final budget = maxSequenceLength - 2; // room for [CLS] and [SEP]
    final truncated =
        pieceIds.length > budget ? pieceIds.sublist(0, budget) : pieceIds;

    final ids = [clsId, ...truncated, sepId];
    return TokenizedInput(
      inputIds: ids,
      attentionMask: List.filled(ids.length, 1),
      tokenTypeIds: List.filled(ids.length, 0),
    );
  }

  /// Lowercase, then split into words and standalone punctuation marks.
  List<String> _basicTokenize(String text) {
    final lower = text.toLowerCase();
    final words = <String>[];
    final buf = StringBuffer();

    void flush() {
      if (buf.isNotEmpty) {
        words.add(buf.toString());
        buf.clear();
      }
    }

    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      if (_isWhitespace(rune)) {
        flush();
      } else if (_isPunctuation(rune)) {
        flush();
        words.add(ch);
      } else {
        buf.write(ch);
      }
    }
    flush();
    return words;
  }

  bool _isWhitespace(int rune) =>
      rune == 0x20 || rune == 0x09 || rune == 0x0A || rune == 0x0D;

  bool _isPunctuation(int rune) {
    // ASCII punctuation/symbol ranges — matches BERT's basic tokenizer.
    return (rune >= 0x21 && rune <= 0x2F) ||
        (rune >= 0x3A && rune <= 0x40) ||
        (rune >= 0x5B && rune <= 0x60) ||
        (rune >= 0x7B && rune <= 0x7E);
  }

  /// Greedy longest-match-first WordPiece split of a single word.
  List<int> _wordPieceIds(String word) {
    if (word.length > _maxWordChars) return [unkId];

    final ids = <int>[];
    var start = 0;
    while (start < word.length) {
      var end = word.length;
      String? matched;
      while (end > start) {
        final piece =
            (start == 0 ? '' : '##') + word.substring(start, end);
        if (_vocab.containsKey(piece)) {
          matched = piece;
          break;
        }
        end--;
      }
      if (matched == null) return [unkId];
      ids.add(_vocab[matched]!);
      start = end;
    }
    return ids;
  }
}
