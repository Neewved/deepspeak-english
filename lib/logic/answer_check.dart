import 'text_tools.dart';

class AnswerCheck {
  AnswerCheck(this.ok, this.groupHits);
  final bool ok;
  final List<bool> groupHits;
}

bool _containsPhrase(List<String> heard, List<String> phrase) {
  if (phrase.isEmpty) return false;
  if (phrase.length == 1) {
    final p = phrase.first;
    for (final h in heard) {
      if (h == p) return true;
      if (p.length >= 4 && isCloseWord(p, h)) return true;
      // plural / verb -s forms
      if (h == '${p}s' || p == '${h}s' || h == '${p}es') return true;
    }
    return false;
  }
  for (var i = 0; i + phrase.length <= heard.length; i++) {
    var all = true;
    for (var k = 0; k < phrase.length; k++) {
      if (heard[i + k] != phrase[k]) {
        all = false;
        break;
      }
    }
    if (all) return true;
  }
  return false;
}

/// Checks a spoken answer: every keyword group needs one of its alternatives.
AnswerCheck checkAnswer(String transcript, List<List<String>> groups) {
  final heard = normalizeWords(transcript);
  final hits = <bool>[];
  for (final g in groups) {
    hits.add(g.any((alt) => _containsPhrase(heard, normalizeWords(alt))));
  }
  return AnswerCheck(heard.isNotEmpty && hits.every((h) => h), hits);
}
