import 'package:ava/game/domain/lore/prose_markup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a heading line is its words and a stop, in the case people say it', () {
    expect(plainProse('# SIEGE OF TIBER \nThe siege began.'), 'Siege of Tiber.\nThe siege began.');
    expect(plainProse('Done.\n\n# BACKGROUND\n\nOn 18 February'), 'Done.\n\nBackground.\n\nOn 18 February');
    expect(plainProse('## The Siege ##\nIt began.'), 'The Siege.\nIt began.');
    expect(plainProse('# Why?\nBecause.'), 'Why?\nBecause.');
  });

  test('a hash that is no heading stays', () {
    expect(plainProse('Ship #1 in the race'), 'Ship #1 in the race');
    expect(plainProse('#1 seed'), '#1 seed');
  });

  test('bold and italic keep the words, a multiplication sign stays', () {
    expect(plainProse('It was **the** end, and *then* some.'), 'It was the end, and then some.');
    expect(plainProse('5 * 3 and 2 * 4'), '5 * 3 and 2 * 4');
  });
}
