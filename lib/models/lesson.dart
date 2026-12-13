import '../logic/text_tools.dart';

class VocabItem {
  VocabItem(this.phrase, this.meaning, this.example);
  final String phrase;
  final String meaning;
  final String example;
}

class MiniItem {
  MiniItem.statement(this.text)
    : isQuestion = false,
      answer = '',
      keywords = const [];
  MiniItem.question(this.text, this.answer, this.keywords) : isQuestion = true;

  final bool isQuestion;
  final String text;
  final String answer;
  final List<List<String>> keywords;
}

class PovStory {
  PovStory(this.title, this.tense, this.paragraphs);
  final String title;
  final String tense;
  final List<String> paragraphs;

  List<String> get sentences => [
    for (final p in paragraphs) ...splitSentences(p),
  ];
}

class Lesson {
  Lesson({
    required this.id,
    required this.title,
    required this.titleVi,
    required this.level,
    required this.summaryVi,
    required this.paragraphs,
    required this.vocab,
    required this.miniStory,
    required this.pov,
    required this.speakPrompts,
  });

  final String id;
  final String title;
  final String titleVi;
  final int level;
  final String summaryVi;
  final List<String> paragraphs;
  final List<VocabItem> vocab;
  final List<MiniItem> miniStory;
  final PovStory pov;
  final List<String> speakPrompts;

  List<String> get sentences => [
    for (final p in paragraphs) ...splitSentences(p),
  ];

  /// Number of sentences a paragraph splits into.
  static int fromParagraphCount(String paragraph) =>
      splitSentences(paragraph).length;

  int get wordCount => normalizeWords(paragraphs.join(' ')).length;

  int get questionCount => miniStory.where((m) => m.isQuestion).length;

  /// Short sentences that work for dictation and listen-and-repeat.
  List<String> get dictationSentences {
    final all = [...sentences, ...pov.sentences];
    final seen = <String>{};
    return [
      for (final s in all)
        if (normalizeWords(s).length >= 3 &&
            normalizeWords(s).length <= 16 &&
            seen.add(s))
          s,
    ];
  }

  String get levelLabel => switch (level) {
    1 => 'Dễ',
    2 => 'Trung bình',
    _ => 'Nâng cao',
  };

  factory Lesson.fromJson(Map<String, dynamic> j) {
    final pov = j['pov'] as Map<String, dynamic>;
    return Lesson(
      id: j['id'] as String,
      title: j['title'] as String,
      titleVi: j['titleVi'] as String,
      level: j['level'] as int,
      summaryVi: j['summaryVi'] as String,
      paragraphs: (j['paragraphs'] as List).cast<String>(),
      vocab: [
        for (final v in (j['vocab'] as List).cast<Map<String, dynamic>>())
          VocabItem(
            v['phrase'] as String,
            v['meaning'] as String,
            v['example'] as String,
          ),
      ],
      miniStory: [
        for (final m in (j['miniStory'] as List).cast<Map<String, dynamic>>())
          m['type'] == 'question'
              ? MiniItem.question(m['text'] as String, m['answer'] as String, [
                  for (final g in m['keywords'] as List)
                    (g as List).cast<String>(),
                ])
              : MiniItem.statement(m['text'] as String),
      ],
      pov: PovStory(
        pov['title'] as String,
        pov['tense'] as String,
        (pov['paragraphs'] as List).cast<String>(),
      ),
      speakPrompts: (j['speakPrompts'] as List).cast<String>(),
    );
  }
}
