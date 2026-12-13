/// Text helpers shared by scoring, answer checking and the players.
library;

const _ones = [
  'zero',
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
  'eleven',
  'twelve',
  'thirteen',
  'fourteen',
  'fifteen',
  'sixteen',
  'seventeen',
  'eighteen',
  'nineteen',
];
const _tens = [
  '',
  '',
  'twenty',
  'thirty',
  'forty',
  'fifty',
  'sixty',
  'seventy',
  'eighty',
  'ninety',
];

/// Spells out 0..9999 the way a speech recogniser or a learner would say it.
String numberToWords(int n) {
  if (n < 0 || n > 9999) return n.toString();
  if (n < 20) return _ones[n];
  if (n < 100) {
    final t = _tens[n ~/ 10];
    return n % 10 == 0 ? t : '$t ${_ones[n % 10]}';
  }
  if (n < 1000) {
    final rest = n % 100;
    final head = '${_ones[n ~/ 100]} hundred';
    return rest == 0 ? head : '$head ${numberToWords(rest)}';
  }
  final rest = n % 1000;
  final head = '${numberToWords(n ~/ 1000)} thousand';
  return rest == 0 ? head : '$head ${numberToWords(rest)}';
}

const Map<String, String> _whole = {
  "won't": 'will not',
  "can't": 'can not',
  'cannot': 'can not',
  "shan't": 'shall not',
  "i'm": 'i am',
  "let's": 'let us',
  "it's": 'it is',
  "he's": 'he is',
  "she's": 'she is',
  "that's": 'that is',
  "what's": 'what is',
  "there's": 'there is',
  "here's": 'here is',
  "who's": 'who is',
  "where's": 'where is',
  'gonna': 'going to',
  'wanna': 'want to',
  'okay': 'ok',
  'grandma': 'grandma',
  'mum': 'mom',
};

/// Splits [text] into lowercase comparable words: contractions expanded,
/// digits spelled out, punctuation removed.
List<String> normalizeWords(String text) {
  var s = text
      .toLowerCase()
      .replaceAll(RegExp('[‘’ʼ`]'), "'")
      .replaceAll(RegExp('[“”]'), '"')
      .replaceAll(RegExp(r'[-–—/]'), ' ');
  final out = <String>[];
  for (var raw in s.split(RegExp(r'\s+'))) {
    var w = raw.replaceAll(RegExp(r"[^a-z0-9'%]"), '');
    w = w.replaceAll(RegExp(r"^'+|'+$"), '');
    if (w.isEmpty) continue;
    if (RegExp(r'^\d+%$').hasMatch(w)) {
      out.addAll(
        normalizeWords(
          '${numberToWords(int.parse(w.substring(0, w.length - 1)))} percent',
        ),
      );
      continue;
    }
    if (RegExp(r'^\d+$').hasMatch(w)) {
      final n = int.tryParse(w);
      if (n != null) {
        out.addAll(numberToWords(n).split(' '));
        continue;
      }
    }
    final mapped = _whole[w];
    if (mapped != null) {
      out.addAll(mapped.split(' '));
      continue;
    }
    if (w.endsWith("n't")) {
      out.addAll([w.substring(0, w.length - 3), 'not']);
      continue;
    }
    final m = RegExp(r"^(.+)'(re|ll|ve|d|m)$").firstMatch(w);
    if (m != null) {
      const tails = {
        're': 'are',
        'll': 'will',
        've': 'have',
        'd': 'would',
        'm': 'am',
      };
      out.addAll([m.group(1)!.replaceAll("'", ''), tails[m.group(2)]!]);
      continue;
    }
    w = w.replaceAll("'", '');
    if (w.isNotEmpty) out.add(w);
  }
  return out;
}

/// Splits a paragraph into sentences, keeping closing quotes with them.
List<String> splitSentences(String paragraph) {
  final re = RegExp(r'[^.!?]+(?:[.!?]+["”’)]*|$)');
  return re
      .allMatches(paragraph)
      .map((m) => m.group(0)!.trim())
      .where((s) => RegExp('[A-Za-z0-9]').hasMatch(s))
      .toList();
}

/// Levenshtein distance between two short strings.
int editDistance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// A rough sound key so that "colour"/"color" or "nite"/"night" match.
String soundKey(String w) {
  var s = w
      .replaceAll('ph', 'f')
      .replaceAll('gh', '')
      .replaceAll('ck', 'k')
      .replaceAll('wh', 'w')
      .replaceAll('kn', 'n')
      .replaceAll('wr', 'r')
      .replaceAll(RegExp('[cq]'), 'k')
      .replaceAll('z', 's')
      .replaceAll('x', 'ks');
  if (s.isEmpty) return s;
  final head = s[0];
  final tail = s.substring(1).replaceAll(RegExp('[aeiouyhw]'), '');
  final buf = StringBuffer(head);
  for (final ch in tail.split('')) {
    if (buf.toString().endsWith(ch)) continue;
    buf.write(ch);
  }
  return buf.toString();
}

/// True when [heard] is close enough to [target] to be a near miss
/// (an accent or recogniser slip rather than a different word).
bool isCloseWord(String target, String heard) {
  if (target == heard) return true;
  if (target.length < 3 || heard.length < 3) return false;
  final d = editDistance(target, heard);
  final limit = target.length >= 7 ? 2 : 1;
  if (d <= limit) return true;
  return target.length >= 5 &&
      (target.length - heard.length).abs() <= 2 &&
      soundKey(target) == soundKey(heard);
}

/// Words per minute, or 0 when the duration is too short to trust.
double wordsPerMinute(int words, Duration d) {
  if (words == 0 || d.inMilliseconds < 400) return 0;
  return words / (d.inMilliseconds / 60000.0);
}

String dayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
