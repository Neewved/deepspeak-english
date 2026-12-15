// Writes every line the app may speak from its own content to
// tool/voice/texts.json, for tool/voice/generate.py to record.
// Run: flutter test tool/voice/dump_texts_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:deepspeak/logic/games.dart';
import 'package:deepspeak/logic/text_tools.dart';
import 'package:deepspeak/models/lesson.dart';
import 'package:deepspeak/models/progress.dart';
import 'package:deepspeak/services/studio_voice.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dump voice texts', () {
    final raw = jsonDecode(
      File('assets/lessons.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final lessons = [
      for (final l in (raw['lessons'] as List).cast<Map<String, dynamic>>())
        Lesson.fromJson(l),
    ];
    final lines = <String>{};
    final words = <String>{};
    // Whole story paragraphs, each read in one go so that the voice carries
    // the story from sentence to sentence (the Listen screen plays these).
    final paras = <String>{};
    // Short lines are recorded whole, for their natural flow; longer ones
    // sentence by sentence, which the app plays one after another.
    void line(String s) {
      final t = s.trim();
      if (t.length <= 160 && normalizeWords(t).isNotEmpty) lines.add(t);
      for (final part in StudioVoice.pieces(t)) {
        if (normalizeWords(part).isNotEmpty) lines.add(part.trim());
      }
    }

    for (final l in lessons) {
      for (final p in [...l.paragraphs, ...l.pov.paragraphs]) {
        if (normalizeWords(p).isNotEmpty) paras.add(p.trim());
      }
      l.sentences.forEach(line);
      l.pov.sentences.forEach(line);
      l.dictationSentences.forEach(line);
      for (final m in l.miniStory) {
        line(m.text);
        if (m.answer.isNotEmpty) line(m.answer);
      }
      for (final v in l.vocab) {
        words.add(v.phrase.trim());
        line(v.example);
      }
      l.speakPrompts.forEach(line);
      for (final w in normalizeWords(
        [...l.paragraphs, ...l.pov.paragraphs].join(' '),
      )) {
        words.add(w);
      }
    }
    gameSentences(lessons).forEach(line);
    for (final m in matchItems(Progress(), lessons)) {
      words.add(m.en);
    }
    for (final p in minimalPairs) {
      words
        ..add(p.a)
        ..add(p.b);
    }
    final dict = jsonDecode(
      File('assets/dict.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    words.addAll((dict['w'] as Map<String, dynamic>).keys);
    for (final s in StudioVoice.uiLines) {
      line(s);
    }
    // One recording per spoken key.
    List<List<String>> keyed(Iterable<String> texts, Set<String> taken) => [
      for (final t in texts.toList()..sort())
        if (normalizeWords(t).isNotEmpty &&
            taken.add(normalizeWords(t).join(' ')))
          [t, normalizeWords(t).join(' ')],
    ];
    final taken = <String>{};
    final lineList = keyed(lines, taken);
    final wordList = keyed(words.map((w) => w.trim()), taken);
    final paraList = keyed(paras, <String>{});
    Directory('build').createSync(recursive: true);
    File('tool/voice/texts.json').writeAsStringSync(
      const JsonEncoder.withIndent(' ')
          .convert({'lines': lineList, 'words': wordList, 'paras': paraList}),
    );
    // ignore: avoid_print
    print(
      'lines ${lineList.length}, words ${wordList.length}, '
      'paras ${paraList.length}',
    );
  });
}
