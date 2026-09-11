import 'dart:io';

import 'package:ava/core/ml/wordpiece_tokenizer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;
  late WordPieceTokenizer tokenizer;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('wordpiece_test');
    // id == line number: [PAD]=0 [UNK]=1 [CLS]=2 [SEP]=3 gear=4 land=5
    // ##ing=6 cycle=7
    final vocabFile = File(p.join(tmp.path, 'vocab.txt'));
    vocabFile.writeAsStringSync(
        '[PAD]\n[UNK]\n[CLS]\n[SEP]\ngear\nland\n##ing\ncycle\n');
    tokenizer = await WordPieceTokenizer.loadFromFile(vocabFile.path);
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  test('wraps with [CLS]/[SEP] and greedily splits known words', () {
    final encoded = tokenizer.encode('landing gear');

    expect(encoded.inputIds, [2, 5, 6, 4, 3]); // CLS land ##ing gear SEP
    expect(encoded.attentionMask, List.filled(5, 1));
    expect(encoded.tokenTypeIds, List.filled(5, 0));
  });

  test('unknown words map to [UNK]', () {
    final encoded = tokenizer.encode('xyz gear');
    expect(encoded.inputIds, [2, 1, 4, 3]); // CLS UNK gear SEP
  });

  test('splits punctuation off as its own token', () {
    final encoded = tokenizer.encode('gear!');
    // "gear" then "!" (unknown on its own) -> CLS gear UNK SEP
    expect(encoded.inputIds, [2, 4, 1, 3]);
  });

  test('is case-insensitive', () {
    final encoded = tokenizer.encode('GEAR');
    expect(encoded.inputIds, [2, 4, 3]);
  });

  test('truncates to fit maxSequenceLength including CLS/SEP', () {
    final encoded =
        tokenizer.encode('landing gear', maxSequenceLength: 3);
    // budget = 3 - 2 = 1 wordpiece kept: CLS land SEP
    expect(encoded.inputIds, [2, 5, 3]);
  });
}
