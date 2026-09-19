import 'package:ava/core/text/clause_split.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a single-clause phrase with no separator stays one clause', () {
    expect(splitClauses('get ready to take off'), ['get ready to take off']);
  });

  test('splits on comma', () {
    expect(
      splitClauses('request take off, turn on lights'),
      ['request take off', 'turn on lights'],
    );
  });

  test('splits on standalone "and"', () {
    expect(
      splitClauses('turn on lights and turn on quantum'),
      ['turn on lights', 'turn on quantum'],
    );
  });

  test('splits on standalone "then"', () {
    expect(
      splitClauses('open the doors then turn on lights'),
      ['open the doors', 'turn on lights'],
    );
  });

  test('combines commas and "and" across three clauses', () {
    expect(
      splitClauses('request take off, turn on lights and turn on quantum'),
      ['request take off', 'turn on lights', 'turn on quantum'],
    );
  });

  test('"and" inside a word is not a separator', () {
    expect(splitClauses('stand by and land the ship'),
        ['stand by', 'land the ship']);
  });

  test('is case-insensitive on conjunctions', () {
    expect(splitClauses('lights AND quantum'), ['lights', 'quantum']);
  });

  test('drops empty clauses from stray separators', () {
    expect(splitClauses('lights, , quantum'), ['lights', 'quantum']);
    expect(splitClauses(' , lights,'), ['lights']);
  });

  test('empty input yields no clauses', () {
    expect(splitClauses(''), isEmpty);
    expect(splitClauses('   '), isEmpty);
  });
}
