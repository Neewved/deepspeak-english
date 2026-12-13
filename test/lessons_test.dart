import 'dart:convert';
import 'dart:io';

import 'package:deepspeak/logic/answer_check.dart';
import 'package:deepspeak/logic/text_tools.dart';
import 'package:deepspeak/models/lesson.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final raw = jsonDecode(
    File('assets/lessons.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final lessons = [
    for (final l in (raw['lessons'] as List).cast<Map<String, dynamic>>())
      Lesson.fromJson(l),
  ];

  test('there are lessons with unique ids', () {
    expect(lessons.length, greaterThanOrEqualTo(6));
    expect(lessons.map((l) => l.id).toSet().length, lessons.length);
  });

  for (final l in lessons) {
    group(l.id, () {
      test('text splits into sentences', () {
        expect(l.sentences.length, greaterThan(10));
        expect(l.pov.sentences.length, greaterThan(5));
        for (final s in [...l.sentences, ...l.pov.sentences]) {
          expect(normalizeWords(s), isNotEmpty, reason: s);
        }
        // Paragraph counts used by the player add up.
        expect(
          l.paragraphs.map(Lesson.fromParagraphCount).reduce((a, b) => a + b),
          l.sentences.length,
        );
      });
      test('every model answer passes its own check', () {
        for (final q in l.miniStory.where((m) => m.isQuestion)) {
          expect(q.keywords, isNotEmpty, reason: q.text);
          expect(
            checkAnswer(q.answer, q.keywords).ok,
            isTrue,
            reason: '${q.text} -> ${q.answer}',
          );
        }
      });
      test('a wrong short answer fails', () {
        for (final q in l.miniStory.where((m) => m.isQuestion)) {
          expect(
            checkAnswer('banana pizza elephant', q.keywords).ok,
            q.keywords.any((g) => g.contains('banana')),
            reason: q.text,
          );
        }
      });
      test('vocab phrases appear in their examples', () {
        for (final v in l.vocab) {
          final ex = normalizeWords(v.example).join(' ');
          final ph = normalizeWords(v.phrase.replaceAll(',', ''));
          // Allow one inflected word (e.g. "smells" vs "smell").
          final hits = ph.where((w) => ex.contains(w)).length;
          expect(hits, greaterThanOrEqualTo(ph.length - 1), reason: v.phrase);
        }
      });
      test('there is dictation material', () {
        expect(l.dictationSentences.length, greaterThan(10));
      });
    });
  }
}
