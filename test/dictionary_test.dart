import 'dart:convert';
import 'dart:io';

import 'package:deepspeak/services/dictionary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final j =
      jsonDecode(File('assets/dict.json').readAsStringSync())
          as Map<String, dynamic>;
  final d = Dictionary(
    j['w'] as Map<String, dynamic>,
    j['f'] as Map<String, dynamic>,
  );

  test('has the everyday words of the lessons', () {
    expect(d.length, greaterThan(5000));
    for (final w in ['the', 'happy', 'wonder', 'because', 'travel']) {
      expect(d.lookUp(w), isNotNull, reason: w);
    }
  });

  test('finds the base form of a changed word', () {
    expect(d.lookUp('Went,')!.word, 'go');
    expect(d.lookUp('is')!.word, 'be');
    expect(d.lookUp('cities')!.word, 'city');
    expect(d.lookUp('stopped')!.word, 'stop');
  });

  test('entries have meanings and examples', () {
    final e = d.lookUp('happy')!;
    expect(e.ipa, isNotEmpty);
    expect(e.shortMeaning, isNotEmpty);
    expect(e.senses.expand((s) => s.examples), isNotEmpty);
  });

  test('unknown words have no entry', () {
    expect(d.lookUp('aaaahhh'), isNull);
    expect(d.lookUp('...'), isNull);
  });
}
