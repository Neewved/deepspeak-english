/// The game center: content for four quick games built from the lessons,
/// plus the scoring they share.
library;

import 'dart:math' as math;

import '../models/lesson.dart';
import '../models/progress.dart';
import 'text_tools.dart';

/// The four games.
class GameId {
  static const order = 'order';
  static const pick = 'pick';
  static const pairs = 'pairs';
  static const match = 'match';

  static const all = [order, pick, pairs, match];
}

class GameInfo {
  const GameInfo(this.id, this.icon, this.title, this.detail, this.skill);
  final String id;
  final String icon;
  final String title;
  final String detail;

  /// The skill its time counts under (see Skill in xp.dart).
  final String skill;
}

const gameInfos = <GameInfo>[
  GameInfo(
    GameId.order,
    '🧩',
    'Xếp câu',
    'Nghe câu, chạm các từ theo đúng thứ tự',
    'listen',
  ),
  GameInfo(
    GameId.pick,
    '👂',
    'Nghe chọn đúng',
    'Nghe câu, chọn câu đúng giữa các câu gần giống',
    'listen',
  ),
  GameInfo(
    GameId.pairs,
    '🔤',
    'Cặp âm dễ nhầm',
    'Phân biệt ship với sheep, light với right',
    'pron',
  ),
  GameInfo(
    GameId.match,
    '⚡',
    'Ghép từ nhanh',
    'Ghép từ tiếng Anh với nghĩa trong 60 giây',
    'vocab',
  ),
];

GameInfo gameInfo(String id) => gameInfos.firstWhere((g) => g.id == id);

/// Score, hearts and combo for one play.
class GameSession {
  GameSession({this.rounds = 10, this.hearts = 3});

  /// Rounds in a play; the timed game passes a large number.
  final int rounds;

  /// Mistakes left; null for a game without hearts.
  int? hearts;

  int score = 0;
  int combo = 0;
  int bestCombo = 0;
  int right = 0;
  int wrong = 0;
  int round = 0;

  bool get over => (hearts != null && hearts! <= 0) || round >= rounds;

  /// 0..100: share of answers that were right.
  double get accuracy => right + wrong == 0 ? 0 : right * 100 / (right + wrong);

  /// Points for a right answer: the base, plus 2 for each answer in a row
  /// before it (up to +20).
  static int pointsFor(int combo, {int base = 10}) =>
      base + 2 * math.min(combo - 1, 10);

  /// Counts an answer and returns the points it earned.
  int answer(bool ok, {int base = 10}) {
    round++;
    if (!ok) {
      combo = 0;
      wrong++;
      if (hearts != null) hearts = hearts! - 1;
      return 0;
    }
    combo++;
    right++;
    if (combo > bestCombo) bestCombo = combo;
    final pts = pointsFor(combo, base: base);
    score += pts;
    return pts;
  }

  /// Extra points that are not an answer (a bonus).
  void addBonus(int pts) => score += pts;
}

/// XP for a finished play: a tenth of the score, 2 to 40.
int gameXp(int score) => (score / 10).round().clamp(2, 40);

/// XP for beating an earlier record.
const int recordBonusXp = 10;

// ---------------------------------------------------------------------------
// Sentences

final _quotes = RegExp('["“”]');

/// Short sentences (4 to 10 words) from the built-in lessons, without quote
/// marks, each once.
List<String> gameSentences(List<Lesson> lessons) {
  final seen = <String>{};
  final out = <String>[];
  for (final l in lessons) {
    final all = [
      ...l.sentences,
      ...l.pov.sentences,
      for (final m in l.miniStory) m.text,
    ];
    for (final raw in all) {
      final s = raw.replaceAll(_quotes, '').trim();
      final n = s.split(RegExp(r'\s+')).length;
      if (n < 4 || n > 10) continue;
      if (seen.add(s.toLowerCase())) out.add(s);
    }
  }
  return out;
}

/// The tokens of [sentence] as shown on the word tiles.
List<String> sentenceTokens(String sentence) => sentence
    .replaceAll(_quotes, '')
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .toList();

/// One round of "Xếp câu": the sentence's tokens and the order the tiles
/// are shown in (indexes into [tokens]).
class OrderRound {
  OrderRound(this.sentence, this.tokens, this.shuffled);
  final String sentence;
  final List<String> tokens;
  final List<int> shuffled;

  /// True when the tiles picked spell the sentence (equal words may be
  /// picked in either order).
  bool isRight(List<int> picked) {
    if (picked.length != tokens.length) return false;
    for (var i = 0; i < picked.length; i++) {
      if (_bare(tokens[picked[i]]) != _bare(tokens[i])) return false;
    }
    return true;
  }

  /// Whether picking [next] after [picked] still matches the sentence.
  bool fits(List<int> picked, int next) =>
      picked.length < tokens.length &&
      _bare(tokens[next]) == _bare(tokens[picked.length]);
}

String _bare(String w) => w.toLowerCase().replaceAll(RegExp(r"[^a-z0-9']"), '');

OrderRound orderRound(String sentence, math.Random r) {
  final tokens = sentenceTokens(sentence);
  final idx = List<int>.generate(tokens.length, (i) => i);
  for (var tries = 0; tries < 8; tries++) {
    idx.shuffle(r);
    final same = [
      for (var i = 0; i < idx.length; i++) tokens[idx[i]] == tokens[i],
    ].every((x) => x);
    if (!same) break;
  }
  return OrderRound(sentence, tokens, idx);
}

/// Words that sound close but not the same (no true homophones like
/// there and their), for the wrong options of "Nghe chọn
/// đúng".
const Map<String, String> confusables = {
  'he': 'she',
  'she': 'he',
  'his': 'her',
  'her': 'his',
  'him': 'them',
  'them': 'him',
  'a': 'the',
  'the': 'a',
  'in': 'on',
  'on': 'in',
  'at': 'in',
  'is': 'was',
  'was': 'is',
  'are': 'were',
  'were': 'are',
  'can': "can't",
  "can't": 'can',
  'this': 'these',
  'these': 'this',
  'that': 'this',
  'live': 'leave',
  'leave': 'live',
  'think': 'sink',
  'three': 'tree',
  'tree': 'three',
  'walk': 'work',
  'work': 'walk',
  'sit': 'seat',
  'ship': 'sheep',
  'full': 'fool',
  'every': 'very',
  'very': 'every',
  'some': 'same',
  'then': 'than',
  'feel': 'fill',
  'has': 'had',
  'had': 'has',
  'do': 'does',
  'does': 'do',
  'will': 'would',
  'would': 'will',
  'come': 'came',
  'came': 'come',
  'go': 'goes',
  'goes': 'go',
  'went': 'want',
  'right': 'light',
  'light': 'right',
  'long': 'wrong',
  'play': 'pray',
  'fast': 'first',
  'first': 'fast',
  'not': 'now',
  'now': 'not',
  'big': 'bag',
  'man': 'men',
  'men': 'man',
  'cat': 'cut',
};

/// One round of "Nghe chọn đúng": the right sentence and the options.
class PickRound {
  PickRound(this.answer, this.options);
  final String answer;
  final List<String> options;
  int get rightIndex => options.indexOf(answer);
}

String _keepCase(String from, String to) {
  if (from.isEmpty || to.isEmpty) return to;
  final first = from[0];
  if (first.toUpperCase() == first && first.toLowerCase() != first) {
    return to[0].toUpperCase() + to.substring(1);
  }
  return to;
}

/// Short words whose -s form is not a word, so they are never changed by
/// adding or dropping an s.
const _noSuffix = {
  'with',
  'most',
  'they',
  'their',
  'there',
  'this',
  'that',
  'these',
  'those',
  'very',
  'every',
  'from',
  'into',
  'about',
  'what',
  'when',
  'where',
  'which',
  'while',
  'your',
  'yours',
  'some',
  'much',
  'many',
  'more',
  'only',
  'also',
  'just',
  'then',
  'than',
  'them',
  'here',
  'does',
  'goes',
  'has',
  'was',
  'his',
  'its',
  'yes',
  'always',
  'perhaps',
  'less',
  'unless',
  'because',
  'before',
  'after',
  'again',
  'even',
  'never',
  'often',
  'over',
  'under',
  'still',
  'same',
  'each',
  'both',
  'such',
  'will',
  'would',
  'could',
  'should',
  'might',
  'must',
  'have',
  'were',
  'been',
  'being',
  'onto',
  'upon',
  'across',
  'news',
  'english',
  'grammar',
  'nothing',
  'something',
  'anything',
  'everything',
  'everyone',
  'someone',
  'anyone',
  'today',
  'tomorrow',
  'yesterday',
  'slowly',
  'quickly',
  'happy',
  'easy',
  'little',
  'next',
  'other',
  'another',
  'really',
};

/// Sentences that sound almost like [sentence]: first one word swapped for
/// a word that sounds close, then an -s or -ed added or dropped, then two
/// neighbouring words swapped. Each group is in a random order when [r] is
/// given.
List<String> nearSentences(String sentence, [math.Random? r]) {
  final tokens = sentenceTokens(sentence);
  final sound = <String>[], ending = <String>[], order = <String>[];
  final punct = RegExp(r"^([^A-Za-z']*)([A-Za-z']+)([^A-Za-z']*)$");
  String withWord(int i, String pre, String word, String s, String post) {
    final t = [...tokens];
    t[i] = '$pre${_keepCase(word, s)}$post';
    return t.join(' ');
  }

  for (var i = 0; i < tokens.length; i++) {
    final m = punct.firstMatch(tokens[i]);
    if (m == null) continue;
    final pre = m.group(1)!, word = m.group(2)!, post = m.group(3)!;
    final low = word.toLowerCase();
    if (confusables[low] case final c?) {
      sound.add(withWord(i, pre, word, c, post));
    }
    if (_noSuffix.contains(low) || confusables.containsKey(low)) continue;
    if (low.length < 4 || low.contains("'")) continue;
    final String? changed;
    if (low.endsWith('ed') && low.length > 5) {
      changed = low.substring(0, low.length - 2);
    } else if (low.endsWith('s') && !low.endsWith('ss')) {
      changed = low.substring(0, low.length - 1);
    } else if (!low.endsWith('ing') && !low.endsWith('ly')) {
      changed = low.endsWith('y') ? null : '${low}s';
    } else {
      changed = null;
    }
    if (changed != null) ending.add(withWord(i, pre, word, changed, post));
  }
  // Two neighbouring words swapped (not the first word, to keep the case).
  for (var i = 1; i + 1 < tokens.length; i++) {
    if (_bare(tokens[i]) == _bare(tokens[i + 1])) continue;
    if (RegExp(r'[.,!?;:]$').hasMatch(tokens[i + 1])) continue;
    final t = [...tokens];
    final a = t[i];
    t[i] = t[i + 1];
    t[i + 1] = a;
    order.add(t.join(' '));
  }
  if (r != null) {
    sound.shuffle(r);
    ending.shuffle(r);
    order.shuffle(r);
  }
  final key = normalizeWords(sentence).join(' ');
  return [
    ...sound,
    ...ending,
    ...order,
  ].where((s) => normalizeWords(s).join(' ') != key).toList();
}

/// A round with [count] options, or null when the sentence has too few
/// near versions.
PickRound? pickRound(String sentence, math.Random r, {int count = 3}) {
  final clean = sentenceTokens(sentence).join(' ');
  final near = nearSentences(clean, r);
  final picked = <String>[];
  final keys = {normalizeWords(clean).join(' ')};
  for (final s in near) {
    if (keys.add(normalizeWords(s).join(' '))) picked.add(s);
    if (picked.length == count - 1) break;
  }
  if (picked.length < count - 1) return null;
  final options = [clean, ...picked]..shuffle(r);
  return PickRound(clean, options);
}

// ---------------------------------------------------------------------------
// Minimal pairs

class MinimalPair {
  const MinimalPair(this.a, this.aVi, this.b, this.bVi, this.focus);
  final String a;
  final String aVi;
  final String b;
  final String bVi;

  /// The sound to listen for, in Vietnamese.
  final String focus;
}

/// Pairs of words that Vietnamese speakers often mix up.
const minimalPairs = <MinimalPair>[
  // Long and short i.
  MinimalPair('ship', 'tàu thủy', 'sheep', 'con cừu', 'i ngắn và i dài'),
  MinimalPair('live', 'sống', 'leave', 'rời đi', 'i ngắn và i dài'),
  MinimalPair('sit', 'ngồi', 'seat', 'chỗ ngồi', 'i ngắn và i dài'),
  MinimalPair('fill', 'làm đầy', 'feel', 'cảm thấy', 'i ngắn và i dài'),
  MinimalPair('hit', 'đánh', 'heat', 'hơi nóng', 'i ngắn và i dài'),
  MinimalPair('chip', 'miếng mỏng', 'cheap', 'rẻ', 'i ngắn và i dài'),
  MinimalPair('bit', 'một chút', 'beat', 'đánh bại', 'i ngắn và i dài'),
  // Long and short u.
  MinimalPair('full', 'đầy', 'fool', 'kẻ ngốc', 'u ngắn và u dài'),
  MinimalPair('pull', 'kéo', 'pool', 'hồ bơi', 'u ngắn và u dài'),
  MinimalPair('look', 'nhìn', 'Luke', 'tên Luke', 'u ngắn và u dài'),
  // e and a.
  MinimalPair('bed', 'giường', 'bad', 'tệ', 'e và a bẹt'),
  MinimalPair('men', 'đàn ông', 'man', 'một người đàn ông', 'e và a bẹt'),
  MinimalPair('pen', 'bút', 'pan', 'chảo', 'e và a bẹt'),
  MinimalPair('said', 'đã nói', 'sad', 'buồn', 'e và a bẹt'),
  MinimalPair('set', 'đặt', 'sat', 'đã ngồi', 'e và a bẹt'),
  // a and u.
  MinimalPair('cat', 'con mèo', 'cut', 'cắt', 'a bẹt và ă'),
  MinimalPair('bag', 'túi', 'bug', 'con bọ', 'a bẹt và ă'),
  MinimalPair('match', 'trận đấu', 'much', 'nhiều', 'a bẹt và ă'),
  // th.
  MinimalPair('think', 'nghĩ', 'sink', 'bồn rửa', 'th và s'),
  MinimalPair('thank', 'cảm ơn', 'sank', 'đã chìm', 'th và s'),
  MinimalPair('three', 'số ba', 'tree', 'cái cây', 'th và t'),
  MinimalPair('thin', 'mỏng', 'tin', 'hộp thiếc', 'th và t'),
  MinimalPair('both', 'cả hai', 'boat', 'con thuyền', 'th cuối và t cuối'),
  MinimalPair('they', 'họ', 'day', 'ngày', 'th và d'),
  MinimalPair('then', 'rồi thì', 'den', 'hang ổ', 'th và d'),
  MinimalPair('breathe', 'thở', 'breeze', 'gió nhẹ', 'th và z'),
  // l and r.
  MinimalPair('light', 'ánh sáng', 'right', 'đúng', 'l và r'),
  MinimalPair('long', 'dài', 'wrong', 'sai', 'l và r'),
  MinimalPair('play', 'chơi', 'pray', 'cầu nguyện', 'l và r'),
  MinimalPair('fly', 'bay', 'fry', 'chiên', 'l và r'),
  MinimalPair('glass', 'cái ly', 'grass', 'cỏ', 'l và r'),
  // n and l.
  MinimalPair('night', 'ban đêm', 'light', 'ánh sáng', 'n và l'),
  MinimalPair('know', 'biết', 'low', 'thấp', 'n và l'),
  // v, w, b.
  MinimalPair('vest', 'áo gi lê', 'west', 'phía tây', 'v và w'),
  MinimalPair('very', 'rất', 'berry', 'quả mọng', 'v và b'),
  MinimalPair('van', 'xe tải nhỏ', 'ban', 'cấm', 'v và b'),
  // s, sh, z.
  MinimalPair('see', 'nhìn', 'she', 'cô ấy', 's và sh'),
  MinimalPair('sell', 'bán', 'shell', 'vỏ sò', 's và sh'),
  MinimalPair('sip', 'nhấp môi', 'zip', 'khóa kéo', 's và z'),
  MinimalPair('price', 'giá', 'prize', 'giải thưởng', 's cuối và z cuối'),
  MinimalPair(
    'place',
    'nơi chốn',
    'plays',
    'chơi (ngôi 3)',
    's cuối và z cuối',
  ),
  // ch, j, sh.
  MinimalPair('cheap', 'rẻ', 'jeep', 'xe jeep', 'ch và j'),
  MinimalPair('chair', 'cái ghế', 'share', 'chia sẻ', 'ch và sh'),
  MinimalPair('watch', 'xem', 'wash', 'rửa', 'ch cuối và sh cuối'),
  // Final consonants: Vietnamese often drops them.
  MinimalPair('bike', 'xe đạp', 'bite', 'cắn', 'k cuối và t cuối'),
  MinimalPair('back', 'phía sau', 'bat', 'con dơi', 'k cuối và t cuối'),
  MinimalPair('cap', 'mũ lưỡi trai', 'cat', 'con mèo', 'p cuối và t cuối'),
  MinimalPair('right', 'đúng', 'ride', 'cưỡi', 't cuối và d cuối'),
  MinimalPair('hat', 'cái mũ', 'had', 'đã có', 't cuối và d cuối'),
  MinimalPair('seat', 'chỗ ngồi', 'seed', 'hạt giống', 't cuối và d cuối'),
  MinimalPair('pick', 'nhặt', 'pig', 'con heo', 'k cuối và g cuối'),
  MinimalPair('back', 'phía sau', 'bag', 'cái túi', 'k cuối và g cuối'),
  MinimalPair('rope', 'sợi dây', 'robe', 'áo choàng', 'p cuối và b cuối'),
  MinimalPair('half', 'một nửa', 'have', 'có', 'f cuối và v cuối'),
  MinimalPair('fine', 'ổn', 'five', 'số năm', 'có v cuối hay không'),
  MinimalPair('go', 'đi', 'goal', 'mục tiêu', 'có l cuối hay không'),
  MinimalPair('tie', 'cà vạt', 'tight', 'chật', 'có t cuối hay không'),
  MinimalPair(
    'my',
    'của tôi',
    'mine',
    'của tôi (đại từ)',
    'có n cuối hay không',
  ),
  // Endings -s and -ed.
  MinimalPair(
    'book',
    'quyển sách',
    'books',
    'những quyển sách',
    'có s cuối hay không',
  ),
  MinimalPair('cat', 'con mèo', 'cats', 'những con mèo', 'có s cuối hay không'),
  MinimalPair(
    'work',
    'làm việc',
    'worked',
    'đã làm việc',
    'có ed cuối hay không',
  ),
  MinimalPair('walk', 'đi bộ', 'walked', 'đã đi bộ', 'có ed cuối hay không'),
  MinimalPair('want', 'muốn', 'wanted', 'đã muốn', 'có ed cuối hay không'),
  // Other vowels.
  MinimalPair('walk', 'đi bộ', 'work', 'làm việc', 'o và ơ'),
  MinimalPair('want', 'muốn', "won't", 'sẽ không', 'a và âu'),
  MinimalPair('coat', 'áo khoác', 'caught', 'đã bắt', 'âu và o'),
];

/// One round of "Cặp âm dễ nhầm": the pair and which word is said.
class PairRound {
  PairRound(this.pair, this.saysB);
  final MinimalPair pair;
  final bool saysB;
  String get target => saysB ? pair.b : pair.a;
  String get targetVi => saysB ? pair.bVi : pair.aVi;
}

/// [n] rounds with no pair twice in a row.
/// [n] rounds of minimal pairs. With [focuses], only pairs for those sounds
/// are used, topped up with others when there are fewer than five.
List<PairRound> pairRounds(math.Random r, {int n = 10, Set<String>? focuses}) {
  var order = [...minimalPairs]..shuffle(r);
  if (focuses != null && focuses.isNotEmpty) {
    final mine = [
      for (final p in order)
        if (focuses.contains(p.focus)) p,
    ];
    if (mine.isNotEmpty) {
      final rest = [
        for (final p in order)
          if (!focuses.contains(p.focus)) p,
      ];
      while (mine.length < 5 && rest.isNotEmpty) {
        mine.add(rest.removeLast());
      }
      order = mine..shuffle(r);
    }
  }
  return [
    for (var i = 0; i < n; i++)
      PairRound(order[i % order.length], r.nextBool()),
  ];
}

/// How well one sound is heard in the minimal pairs game.
class SoundScore {
  const SoundScore(this.focus, this.right, this.wrong);
  final String focus;
  final int right;
  final int wrong;
  int get total => right + wrong;
  int get accuracy => total == 0 ? 0 : (right * 100 / total).round();
}

/// Every sound heard at least [minTries] times, weakest first.
List<SoundScore> soundScores(Map<String, List<int>> stats, {int minTries = 3}) {
  final out = [
    for (final e in stats.entries)
      if (e.value.length >= 2 && e.value[0] + e.value[1] >= minTries)
        SoundScore(e.key, e.value[0], e.value[1]),
  ];
  out.sort((a, b) {
    final c = a.accuracy.compareTo(b.accuracy);
    return c != 0 ? c : b.total.compareTo(a.total);
  });
  return out;
}

/// The sounds still often mixed up: below [below] percent right.
List<SoundScore> weakSounds(
  Map<String, List<int>> stats, {
  int minTries = 3,
  int below = 80,
}) => [
  for (final s in soundScores(stats, minTries: minTries))
    if (s.accuracy < below) s,
];

// ---------------------------------------------------------------------------
// Word match

class MatchItem {
  const MatchItem(this.en, this.vi);
  final String en;
  final String vi;
}

/// Words and phrases with meanings: the learner's word book first, then the
/// lesson phrases. Sentences are left out (too long for a tile).
List<MatchItem> matchItems(Progress p, List<Lesson> lessons) {
  final out = <MatchItem>[];
  final seen = <String>{};
  void add(String en, String vi) {
    final e = en.trim(), v = vi.trim();
    if (e.isEmpty || v.isEmpty) return;
    if (e.split(' ').length > 4 || v.length > 40) return;
    if (seen.add(e.toLowerCase())) out.add(MatchItem(e, v));
  }

  for (final c in p.cards.values) {
    if (c.kind == 'vocab' && c.group != 'sentence') add(c.back, c.front);
  }
  for (final l in lessons) {
    for (final v in l.vocab) {
      add(v.phrase, v.meaning);
    }
  }
  return out;
}

/// A board of up to [n] items, none with the same meaning twice.
List<MatchItem> matchBoard(
  List<MatchItem> items,
  math.Random r, {
  int n = 5,
  Set<String> avoid = const {},
}) {
  final pool = [...items]..shuffle(r);
  pool.sort(
    (a, b) => (avoid.contains(a.en) ? 1 : 0) - (avoid.contains(b.en) ? 1 : 0),
  );
  final out = <MatchItem>[];
  final vis = <String>{};
  for (final it in pool) {
    if (vis.add(it.vi.toLowerCase())) out.add(it);
    if (out.length == n) break;
  }
  return out;
}

/// Seconds a match play lasts.
const int matchSeconds = 60;

/// Seconds lost for a wrong match.
const int matchPenalty = 3;

/// Seconds gained for clearing a board.
const int matchClearBonus = 5;
