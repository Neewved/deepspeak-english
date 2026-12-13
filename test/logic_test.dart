import 'package:deepspeak/logic/answer_check.dart';
import 'package:deepspeak/logic/scoring.dart';
import 'package:deepspeak/logic/srs.dart';
import 'package:deepspeak/logic/text_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeWords', () {
    test('expands contractions and spells numbers', () {
      expect(normalizeWords("I'm sure it's 10 o'clock, don't worry!"), [
        'i',
        'am',
        'sure',
        'it',
        'is',
        'ten',
        'oclock',
        'do',
        'not',
        'worry',
      ]);
      expect(normalizeWords('He walked 1000 steps'), [
        'he',
        'walked',
        'one',
        'thousand',
        'steps',
      ]);
      expect(normalizeWords('“Don’t worry,” she says.'), [
        'do',
        'not',
        'worry',
        'she',
        'says',
      ]);
      expect(normalizeWords("I'll make you a new one"), [
        'i',
        'will',
        'make',
        'you',
        'a',
        'new',
        'one',
      ]);
      expect(normalizeWords("can't"), ['can', 'not']);
    });
    test('numberToWords', () {
      expect(numberToWords(21), 'twenty one');
      expect(numberToWords(105), 'one hundred five');
      expect(numberToWords(3000), 'three thousand');
    });
  });

  test('splitSentences keeps quotes', () {
    final s = splitSentences(
      'Lan laughs. "Don\'t worry," she says. "Actually, this is delicious. Maybe I need a change."',
    );
    expect(s, [
      'Lan laughs.',
      '"Don\'t worry," she says.',
      '"Actually, this is delicious.',
      'Maybe I need a change."',
    ]);
    expect(splitSentences('No end here'), ['No end here']);
  });

  group('scoreReading', () {
    test('perfect read', () {
      final s = scoreReading('Lan takes a sip.', 'lan takes a sip');
      expect(s.accuracy, 100);
      expect(s.marks.every((m) => m.status == WordStatus.correct), isTrue);
    });
    test('missing and wrong words', () {
      final s = scoreReading(
        'She always orders the same drink.',
        'she orders the same drunk',
      );
      final st = s.marks.map((m) => m.status).toList();
      expect(st, [
        WordStatus.correct,
        WordStatus.missing,
        WordStatus.correct,
        WordStatus.correct,
        WordStatus.correct,
        WordStatus.close,
      ]);
      expect(s.accuracy, closeTo((4 + 0.5) / 6 * 100, 0.01));
      expect(s.troubleWords, ['always']);
    });
    test('substitution shows what was heard', () {
      final s = scoreReading(
        'think about the next tree',
        'sink about the next three',
      );
      expect(s.marks.first.status, isNot(WordStatus.correct));
      expect(s.marks.last.heard, 'three');
    });
    test('digits match spelled numbers and contractions match', () {
      final s = scoreReading(
        "It's my first day. I need 10 minutes.",
        'it is my first day i need ten minutes',
      );
      expect(s.accuracy, 100);
    });
    test('extra words cost a little', () {
      final s = scoreReading('Just go.', 'just go go go go home now');
      expect(s.accuracy, lessThan(100));
      expect(s.extraWords.length, 5);
    });
    test('empty heard gives zero', () {
      expect(scoreReading('Hello there', '').accuracy, 0);
    });
  });

  group('checkAnswer', () {
    test('yes/no and content groups', () {
      expect(
        checkAnswer('No, she doesn\'t. She loves coffee', [
          ['no', 'not', 'coffee'],
        ]).ok,
        isTrue,
      );
      expect(
        checkAnswer('yes', [
          ['no', 'not'],
        ]).ok,
        isFalse,
      );
      expect(
        checkAnswer('ten', [
          ['ten', '10'],
        ]).ok,
        isTrue,
      );
      expect(
        checkAnswer('10 cups', [
          ['ten', '10'],
        ]).ok,
        isTrue,
      );
      expect(
        checkAnswer('a bowl of noodle', [
          ['noodles'],
        ]).ok,
        isTrue,
      );
      expect(
        checkAnswer('', [
          ['x'],
        ]).ok,
        isFalse,
      );
      expect(
        checkAnswer('he could not', [
          ['could not'],
        ]).ok,
        isTrue,
      );
      expect(
        checkAnswer("he couldn't", [
          ["couldn't"],
        ]).ok,
        isTrue,
      );
      expect(
        checkAnswer('penguin', [
          ['penguins'],
        ]).ok,
        isTrue,
      );
    });
  });

  group('srs', () {
    test('good grows the interval, again resets', () {
      final now = DateTime(2026, 1, 1);
      final c = SrsCard(
        id: 'a',
        kind: 'vocab',
        front: 'f',
        back: 'b',
        due: now,
      );
      review(c, Grade.good, now);
      expect(c.intervalDays, 1);
      review(c, Grade.good, now);
      expect(c.intervalDays, 3);
      review(c, Grade.good, now);
      expect(c.intervalDays, closeTo(7.5, 0.01));
      review(c, Grade.again, now);
      expect(c.reps, 0);
      expect(c.lapses, 1);
      expect(c.due, now.add(const Duration(minutes: 10)));
      expect(c.ease, closeTo(2.3, 0.001));
    });
    test('json roundtrip', () {
      final c = SrsCard(
        id: 'a',
        kind: 'pron',
        front: 'f',
        back: 'b',
        due: DateTime(2026),
      );
      final d = SrsCard.fromJson(c.toJson());
      expect(d.id, 'a');
      expect(d.kind, 'pron');
      expect(d.due, DateTime(2026));
    });
  });

  test('speakingBand', () {
    expect(speakingBand(0), 'chưa đo được');
    expect(speakingBand(150), contains('tự nhiên'));
  });
}
