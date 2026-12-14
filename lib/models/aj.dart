/// AJ Hoge (Effortless English) material: courses, units and audio tracks.
///
/// Texts come bundled in assets/ajhoge.json; audio stays in the source
/// repository and is downloaded to the phone when the learner opens a track.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

import '../logic/text_tools.dart';
import 'imported.dart' show Cue;
import 'lesson.dart';

enum AjKind { main, vocab, ms, commentary, pov, guide }

AjKind _kind(String s) => switch (s) {
  'vocab' => AjKind.vocab,
  'ms' => AjKind.ms,
  'commentary' => AjKind.commentary,
  'pov' => AjKind.pov,
  'guide' => AjKind.guide,
  _ => AjKind.main,
};

class AjTrack {
  AjTrack({
    required this.id,
    required this.kind,
    required this.title,
    required this.url,
    required this.bytes,
    required this.seconds,
    required this.words,
    required this.text,
    this.cues = const [],
    this.machineText = false,
  });

  final String id;
  final AjKind kind;
  final String title;

  /// Where the mp3 lives; null for a text-only part.
  final String? url;
  final int bytes;
  final int? seconds;
  final int words;
  final List<String> text;

  /// Sentence timings in the recording, for following along, replaying one
  /// sentence and practising with the real voice.
  final List<Cue> cues;

  /// The text was written by speech recognition, not by the course.
  final bool machineText;

  bool get hasAudio => url != null;
  bool get hasCues => cues.isNotEmpty;
  bool get hasText => text.isNotEmpty;

  double get megabytes => bytes / 1e6;

  /// Words per minute of the recording at normal speed, when the transcript
  /// matches the audio closely enough to tell.
  double? get wpm {
    final s = seconds;
    if (s == null || s < 20 || words < 40) return null;
    final v = words / (s / 60);
    return v >= 70 && v <= 230 ? v : null;
  }

  factory AjTrack.fromJson(Map<String, dynamic> j) => AjTrack(
    id: j['id'] as String,
    kind: _kind(j['kind'] as String),
    title: j['title'] as String,
    url: j['url'] as String?,
    bytes: (j['bytes'] as num?)?.toInt() ?? 0,
    seconds: (j['seconds'] as num?)?.toInt(),
    words: (j['words'] as num?)?.toInt() ?? 0,
    text: (j['text'] as List).cast<String>(),
    cues: [
      for (final c in (j['cues'] as List? ?? const []).cast<List>())
        Cue(
          Duration(milliseconds: (c[0] as num).toInt()),
          Duration(milliseconds: (c[1] as num).toInt()),
          c[2] as String,
        ),
    ],
    machineText: j['asr'] == true,
  );

  /// The track's sentences as a practice lesson for read-along and dictation.
  Lesson practiceLesson(String unitId) => Lesson(
    id: unitId,
    title: title,
    titleVi: title,
    level: 2,
    summaryVi: '',
    paragraphs: hasCues ? [for (final c in cues) c.text] : text,
    vocab: const [],
    miniStory: const [],
    pov: PovStory('', '', const []),
    speakPrompts: const [],
  );
}

class AjUnit {
  AjUnit({
    required this.id,
    required this.title,
    required this.courseId,
    required this.tracks,
    required this.lesson,
  });

  final String id;
  final String title;
  final String courseId;
  final List<AjTrack> tracks;

  /// The unit as a practice lesson: main text, glossed words, mini-story
  /// questions and the point-of-view story.
  final Lesson lesson;

  List<AjTrack> get audioTracks => [
    for (final t in tracks)
      if (t.hasAudio) t,
  ];

  AjTrack? get mainTrack {
    for (final t in tracks) {
      if (t.kind == AjKind.main && t.hasAudio) return t;
    }
    for (final t in tracks) {
      if (t.kind == AjKind.main) return t;
    }
    return null;
  }

  int get totalSeconds => tracks.fold<int>(0, (a, t) => a + (t.seconds ?? 0));

  int get totalBytes => tracks.fold<int>(0, (a, t) => a + t.bytes);

  bool get hasReading => lesson.paragraphs.isNotEmpty;
  bool get hasQuestions => lesson.questionCount > 0;
  bool get hasPov => lesson.pov.paragraphs.isNotEmpty;
}

class AjCourse {
  AjCourse({
    required this.id,
    required this.title,
    required this.summaryVi,
    required this.units,
  });

  final String id;
  final String title;
  final String summaryVi;
  final List<AjUnit> units;

  int get totalSeconds => units.fold<int>(0, (a, u) => a + u.totalSeconds);
}

class AjLibrary {
  AjLibrary(this.courses);
  final List<AjCourse> courses;

  late final Map<String, AjUnit> _byId = {
    for (final c in courses)
      for (final u in c.units) u.id: u,
  };

  AjUnit? unit(String id) => _byId[id];

  AjCourse courseOf(AjUnit u) => courses.firstWhere((c) => c.id == u.courseId);

  /// The unit after [u] in its course, or null at the end.
  AjUnit? next(AjUnit u) {
    final units = courseOf(u).units;
    final i = units.indexOf(u);
    return i >= 0 && i + 1 < units.length ? units[i + 1] : null;
  }

  int get unitCount => courses.fold<int>(0, (a, c) => a + c.units.length);

  static AjLibrary parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return AjLibrary([
      for (final c in (j['courses'] as List).cast<Map<String, dynamic>>())
        AjCourse(
          id: c['id'] as String,
          title: c['title'] as String,
          summaryVi: c['summaryVi'] as String? ?? '',
          units: [
            for (final u in (c['units'] as List).cast<Map<String, dynamic>>())
              AjUnit(
                id: u['id'] as String,
                title: u['title'] as String,
                courseId: c['id'] as String,
                tracks: [
                  for (final t
                      in (u['tracks'] as List).cast<Map<String, dynamic>>())
                    AjTrack.fromJson(t),
                ],
                lesson: Lesson.fromJson(u['lesson'] as Map<String, dynamic>),
              ),
          ],
        ),
    ]);
  }

  static Future<AjLibrary> load(AssetBundle bundle) async =>
      parse(await bundle.loadString('assets/ajhoge.json', cache: false));
}

/// A short fill-the-gap question made from a sentence of the text.
class GapItem {
  GapItem(this.sentence, this.answer, this.options);
  final String sentence;
  final String answer;
  final List<String> options;

  String get masked {
    final re = RegExp('\\b${RegExp.escape(answer)}\\b', caseSensitive: false);
    return sentence.replaceFirst(re, '_____');
  }
}

const _common = {
  'the',
  'and',
  'that',
  'this',
  'with',
  'have',
  'from',
  'they',
  'were',
  'what',
  'when',
  'there',
  'their',
  'about',
  'would',
  'could',
  'just',
  'your',
  'like',
  'know',
  'yeah',
  'really',
  'because',
  'then',
  'them',
  'which',
  'into',
  'some',
  'been',
  'very',
  'said',
  'says',
  'okay',
};

/// Builds listening-check questions: the phone reads a sentence, the learner
/// picks the word they heard in the gap. Picks glossed words first.
List<GapItem> buildGapQuiz(Lesson lesson, {int count = 8, int seed = 1}) {
  final sents = [
    for (final s in lesson.sentences)
      if (normalizeWords(s).length >= 5 && normalizeWords(s).length <= 22) s,
  ];
  if (sents.isEmpty) return [];
  final pool = <String>{
    for (final s in sents)
      for (final w in normalizeWords(s))
        if (w.length >= 4 && !_common.contains(w)) w,
  }.toList()..sort();
  final glossed = {
    for (final v in lesson.vocab)
      for (final w in normalizeWords(v.phrase))
        if (w.length >= 4) w,
  };
  var r = seed * 9301 + 49297;
  int rnd(int n) {
    r = (r * 9301 + 49297) % 233280;
    return n <= 0 ? 0 : r % n;
  }

  final order = [for (var i = 0; i < sents.length; i++) i];
  for (var i = order.length - 1; i > 0; i--) {
    final k = rnd(i + 1);
    final t = order[i];
    order[i] = order[k];
    order[k] = t;
  }
  final out = <GapItem>[];
  for (final i in order) {
    if (out.length >= count) break;
    final s = sents[i];
    final ws = [
      for (final w in normalizeWords(s))
        if (w.length >= 4 && !_common.contains(w)) w,
    ];
    if (ws.isEmpty) continue;
    final pick = ws.firstWhere(
      glossed.contains,
      orElse: () => ws[rnd(ws.length)],
    );
    if (!RegExp(
      '\\b${RegExp.escape(pick)}\\b',
      caseSensitive: false,
    ).hasMatch(s)) {
      continue;
    }
    final others = pool.where((w) => w != pick && !ws.contains(w)).toList();
    if (others.length < 3) continue;
    final opts = <String>{pick};
    var guard = 0;
    while (opts.length < 4 && guard++ < 50) {
      opts.add(others[rnd(others.length)]);
    }
    final list = opts.toList()..sort();
    out.add(GapItem(s, pick, list));
  }
  return out;
}
