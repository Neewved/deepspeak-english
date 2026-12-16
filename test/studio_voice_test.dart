import 'dart:convert';
import 'dart:io';

import 'package:deepspeak/app_state.dart';
import 'package:deepspeak/logic/text_tools.dart';
import 'package:deepspeak/models/lesson.dart';
import 'package:deepspeak/models/progress.dart';
import 'package:deepspeak/services/studio_voice.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

StudioLibrary _lib() => StudioLibrary.fromJson({
  'files': [
    'assets/voice/lines.m4a',
    'assets/voice/words.m4a',
    'assets/voice/paras.m4a',
  ],
  'items': {
    'was there a student': [
      0,
      250,
      1400,
      [0, 200, 450, 800],
    ],
    'yes there was': [
      0,
      1650,
      2600,
      [0, 300, 600],
    ],
    'do not worry she says': [
      0,
      2850,
      4000,
      [0, 150, 300, 700, 900],
    ],
    'yes there was city': [
      2,
      250,
      3000,
      [0, 300, 600, 1500],
    ],
    'city': [
      1,
      250,
      700,
      [0],
    ],
  },
});

void main() {
  test('a paragraph recorded in one take plays in one go', () {
    final v = StudioVoice(fallback: FakeVoice(), library: _lib());
    final (clip, firsts) = v.flowPlan(['Yes, there was.', 'City.'])!;
    expect(clip.file, 2);
    expect(firsts, [0, 3]);
    // No take of the whole paragraph: sentence by sentence as before.
    expect(v.flowPlan(['Was there a student?', 'No.']), isNull);
    v.enabled = false;
    expect(v.flowPlan(['Yes, there was.', 'City.']), isNull);
  });

  test('every story paragraph is its sentences, word for word', () {
    final raw = jsonDecode(
      File('assets/lessons.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    for (final l in (raw['lessons'] as List).cast<Map<String, dynamic>>()) {
      final lesson = Lesson.fromJson(l);
      for (final p in [...lesson.paragraphs, ...lesson.pov.paragraphs]) {
        final parts = splitSentences(p);
        expect(StudioLibrary.key(parts.join(' ')), StudioLibrary.key(p));
        expect(
          parts.length,
          Lesson.fromParagraphCount(p),
          reason: 'the Listen screen groups sentences the same way',
        );
      }
    }
  });

  test('the library finds lines by their words, whatever the punctuation', () {
    final lib = _lib();
    expect(lib['Was there a student?']?.end, 1400);
    expect(lib['was there a STUDENT']?.start, 250);
    expect(lib["“Don't worry,” she says."]?.words.length, 5);
    expect(lib['City']?.file, 1);
    expect(lib['town'], isNull);
  });

  test('a long text plays sentence by sentence when each was recorded', () {
    final v = StudioVoice(fallback: FakeVoice(), library: _lib());
    final steps = v.plan('Was there a student? Yes, there was.')!;
    expect(steps.length, 2);
    expect(steps[1].$2, 'Was there a student? '.length);
    expect(steps[1].$3, 'Yes, there was.');
    // A line that was not recorded is read by the phone, the rest stays.
    final mixed = v.plan('Was there a student? Yes, there was. No.')!;
    expect(mixed.length, 3);
    expect(mixed[2].$1, isNull);
    expect(mixed[2].$3, 'No.');
    expect(v.hasRecording('Was there a student? Yes, there was. No.'), isFalse);
    expect(v.plan('Nothing here. Or here.'), isNull);
    expect(v.hasRecording('city'), isTrue);
  });

  test('word ranges follow the spoken words, contractions included', () {
    const t = "Don't worry, she says.";
    final spans = wordSpans(t);
    expect(spans.length, 5); // do not worry she says
    expect(t.substring(spans[0].$1, spans[0].$2), "Don't");
    expect(spans[1], spans[0]);
    expect(t.substring(spans[2].$1, spans[2].$2), 'worry,');
    expect(t.substring(spans[4].$1, spans[4].$2), 'says.');
  });

  test('lines not recorded, or the voice turned off, use the phone', () async {
    final phone = FakeVoice();
    final v = StudioVoice(fallback: phone, library: _lib());
    await v.speak('Something new.');
    expect(phone.spoken, ['Something new.']);
    v.enabled = false;
    expect(v.plan('city'), isNull);
    await v.speak('city');
    expect(phone.spoken.last, 'city');
  });

  test('the setting turns the recorded voice off and on', () async {
    final v = StudioVoice(fallback: FakeVoice(), library: _lib());
    final raw = jsonDecode(
      File('assets/lessons.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final s = AppState(
      voice: v,
      ear: FakeEar(),
      lessons: [
        for (final l in (raw['lessons'] as List).cast<Map<String, dynamic>>())
          Lesson.fromJson(l),
      ],
    );
    s.settings.studioVoice = false;
    await s.applyVoiceSettings();
    expect(v.enabled, isFalse);
    s.settings.studioVoice = true;
    await s.applyVoiceSettings();
    expect(v.enabled, isTrue);
    final saved = Settings()..load(s.settings.toJson());
    expect(saved.studioVoice, isTrue);
    expect((Settings()..load({})).studioVoice, isTrue);
  });

  test('a narrator lies on top of the shared words', () {
    final base = StudioLibrary.fromJson({
      'files': ['assets/voice/words.m4a'],
      'items': {
        'hello': [
          0,
          0,
          500,
          [0],
        ],
        'yes there was': [
          0,
          600,
          900,
          [0, 100, 200],
        ],
      },
    });
    final own = StudioLibrary.fromJson({
      'files': ['assets/voice/dan/lines.m4a', 'assets/voice/dan/paras.m4a'],
      'items': {
        'yes there was': [
          1,
          10,
          900,
          [0, 300, 600],
        ],
      },
    });
    final lib = base.merge(own);
    expect(lib.files.length, 3);
    expect(lib['Hello']!.file, 0);
    expect(lib['Yes, there was.']!.file, 2);
    expect(lib['Yes, there was.']!.start, 10);
  });

  test('switching narrator loads its library and is saved', () async {
    final loaded = <String>[];
    final v = StudioVoice(
      fallback: FakeVoice(),
      library: _lib(),
      loader: (n) async {
        loaded.add(n);
        return _lib();
      },
    );
    final raw = jsonDecode(
      File('assets/lessons.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final s = AppState(
      voice: v,
      ear: FakeEar(),
      lessons: [
        for (final l in (raw['lessons'] as List).cast<Map<String, dynamic>>())
          Lesson.fromJson(l),
      ],
    );
    expect(s.settings.narrator, defaultNarrator);
    await s.applyVoiceSettings();
    expect(loaded, isEmpty);
    s.settings.narrator = 'brit';
    await s.applyVoiceSettings();
    expect(v.narrator, 'brit');
    expect(loaded, ['brit']);
    await s.applyVoiceSettings();
    expect(loaded, ['brit']);
    expect((Settings()..load(s.settings.toJson())).narrator, 'brit');
    expect((Settings()..load({})).narrator, defaultNarrator);
  });

  StudioLibrary? bundled(String narrator) {
    final f = File('assets/voice/index.json');
    final own = File('assets/voice/$narrator/index.json');
    if (!f.existsSync() || !own.existsSync()) return null;
    StudioLibrary read(File x) => StudioLibrary.fromJson(
      jsonDecode(x.readAsStringSync()) as Map<String, dynamic>,
    );
    return read(f).merge(read(own));
  }

  test('every narrator is bundled with its own lines and paragraphs', () {
    for (final (id, _, _) in narrators) {
      final lib = bundled(id);
      expect(lib, isNotNull, reason: id);
      for (final f in lib!.files) {
        expect(File(f).existsSync(), isTrue, reason: f);
      }
      // Single words come from the shared file, sentences from the narrator.
      expect(lib.files[lib['Was there a student?']!.file], contains('/$id/'));
    }
    final pub = File('pubspec.yaml').readAsStringSync();
    for (final (id, _, _) in narrators) {
      expect(pub, contains('assets/voice/$id/'));
    }
  });

  for (final (narrator, _, _) in narrators) {
    test(
      'every recorded line is in the index when the voice is bundled ($narrator)',
      () {
        final lib = bundled(narrator);
        if (lib == null) return;
        final raw = jsonDecode(
          File('assets/lessons.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        final v = StudioVoice(fallback: FakeVoice(), library: lib);
        final missing = <String>[];
        var total = 0;
        for (final l in (raw['lessons'] as List).cast<Map<String, dynamic>>()) {
          final lesson = Lesson.fromJson(l);
          for (final t in [
            ...lesson.paragraphs,
            ...lesson.sentences,
            for (final m in lesson.miniStory) m.text,
            for (final m in lesson.miniStory)
              if (m.answer.isNotEmpty) m.answer,
            for (final w in lesson.vocab) w.phrase,
            for (final w in lesson.vocab) w.example,
          ]) {
            total++;
            // Every text has its recording; a rare line Whisper could not
            // confirm is read by the phone inside it.
            expect(v.plan(t), isNotNull, reason: t);
            if (!v.hasRecording(t)) missing.add(t);
          }
        }
        expect(
          missing.length,
          lessThanOrEqualTo(total ~/ 50),
          reason: '$missing',
        );
        for (final c in lib.clips.values) {
          expect(c.end, greaterThan(c.start));
          for (var i = 1; i < c.words.length; i++) {
            expect(c.words[i], greaterThanOrEqualTo(c.words[i - 1]));
          }
        }
      },
    );
  }
}
