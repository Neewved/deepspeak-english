import 'text_tools.dart';

enum WordStatus { correct, close, wrong, missing }

/// One word of the target text and what the learner did with it.
class WordMark {
  WordMark(this.display, this.status, {this.heard});

  /// The word as written in the lesson, punctuation included.
  final String display;
  final WordStatus status;

  /// What the recogniser (or the learner's typing) had in its place.
  final String? heard;

  bool get ok => status == WordStatus.correct || status == WordStatus.close;
}

class ReadingScore {
  ReadingScore(this.marks, this.extraWords, this.heardWordCount);

  final List<WordMark> marks;

  /// Words the learner said that are not in the target.
  final List<String> extraWords;
  final int heardWordCount;

  int get correct => marks.where((m) => m.status == WordStatus.correct).length;
  int get close => marks.where((m) => m.status == WordStatus.close).length;

  /// 0..100. A near miss counts as half a word.
  double get accuracy {
    if (marks.isEmpty) return 0;
    final raw = (correct + 0.5 * close) / marks.length * 100;
    // Many extra words (rambling, reading the wrong line) also cost points.
    final penalty = extraWords.length / (marks.length + extraWords.length) * 30;
    return (raw - penalty).clamp(0, 100).toDouble();
  }

  List<String> get troubleWords => marks
      .where((m) => !m.ok)
      .map((m) => normalizeWords(m.display).join(' '))
      .where((w) => w.isNotEmpty)
      .toSet()
      .toList();
}

enum _Op { match, sub, del, ins }

/// Aligns what was heard against the target text word by word.
ReadingScore scoreReading(String target, String heard) {
  // Each display token can expand to several comparable words ("I'm" -> i am).
  final displayTokens = target
      .split(RegExp(r'\s+'))
      .where((t) => t.trim().isNotEmpty)
      .toList();
  final tWords = <String>[];
  final owner = <int>[];
  for (var i = 0; i < displayTokens.length; i++) {
    for (final w in normalizeWords(displayTokens[i])) {
      tWords.add(w);
      owner.add(i);
    }
  }
  final hWords = normalizeWords(heard);

  final n = tWords.length, m = hWords.length;
  final cost = List.generate(n + 1, (_) => List<double>.filled(m + 1, 0));
  final op = List.generate(n + 1, (_) => List<_Op>.filled(m + 1, _Op.match));
  for (var i = 1; i <= n; i++) {
    cost[i][0] = i.toDouble();
    op[i][0] = _Op.del;
  }
  for (var j = 1; j <= m; j++) {
    cost[0][j] = j.toDouble();
    op[0][j] = _Op.ins;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final a = tWords[i - 1], b = hWords[j - 1];
      final subCost = a == b ? 0.0 : (isCloseWord(a, b) ? 0.4 : 1.0);
      var best = cost[i - 1][j - 1] + subCost;
      var bestOp = a == b ? _Op.match : _Op.sub;
      if (cost[i - 1][j] + 1 < best) {
        best = cost[i - 1][j] + 1;
        bestOp = _Op.del;
      }
      if (cost[i][j - 1] + 1 < best) {
        best = cost[i][j - 1] + 1;
        bestOp = _Op.ins;
      }
      cost[i][j] = best;
      op[i][j] = bestOp;
    }
  }

  final wordStatus = List<WordStatus>.filled(n, WordStatus.missing);
  final wordHeard = List<String?>.filled(n, null);
  final extras = <String>[];
  var i = n, j = m;
  while (i > 0 || j > 0) {
    final o = op[i][j];
    if (i > 0 && j > 0 && (o == _Op.match || o == _Op.sub)) {
      final a = tWords[i - 1], b = hWords[j - 1];
      wordStatus[i - 1] = a == b
          ? WordStatus.correct
          : (isCloseWord(a, b) ? WordStatus.close : WordStatus.wrong);
      wordHeard[i - 1] = b;
      i--;
      j--;
    } else if (i > 0 && (o == _Op.del || j == 0)) {
      wordStatus[i - 1] = WordStatus.missing;
      i--;
    } else {
      extras.add(hWords[j - 1]);
      j--;
    }
  }

  // Fold comparable words back onto display tokens: the worst status wins.
  final marks = <WordMark>[];
  for (var d = 0; d < displayTokens.length; d++) {
    final idx = [
      for (var k = 0; k < n; k++)
        if (owner[k] == d) k,
    ];
    if (idx.isEmpty) {
      marks.add(WordMark(displayTokens[d], WordStatus.correct));
      continue;
    }
    var worst = WordStatus.correct;
    final heardParts = <String>[];
    for (final k in idx) {
      if (wordStatus[k].index > worst.index) worst = wordStatus[k];
      if (wordHeard[k] != null) heardParts.add(wordHeard[k]!);
    }
    marks.add(
      WordMark(
        displayTokens[d],
        worst,
        heard: heardParts.isEmpty ? null : heardParts.join(' '),
      ),
    );
  }
  return ReadingScore(marks, extras.reversed.toList(), m);
}

/// A plain-language band for a speaking or reading-aloud speed.
String speakingBand(double wpm) {
  if (wpm <= 0) return 'chưa đo được';
  if (wpm < 80) return 'chậm, cứ thong thả';
  if (wpm < 110) return 'đang tiến bộ';
  if (wpm < 140) return 'tốt';
  if (wpm < 180) return 'tự nhiên như người bản xứ';
  return 'rất nhanh';
}
