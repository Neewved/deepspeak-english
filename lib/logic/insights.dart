/// What the progress screens show: skill levels, badges and memory.
library;

import 'dart:math' as math;

import '../models/progress.dart';
import 'srs.dart';
import 'text_tools.dart';

/// One skill's level (0..100) and how it moved lately.
class SkillLevel {
  const SkillLevel(this.name, this.value, this.trend, this.hint);
  final String name;
  final double value;

  /// Recent results minus the ones before them; 0 when unknown.
  final double trend;
  final String hint;
}

double _avg(Iterable<double> v) =>
    v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;

/// Average of the last [n] values, and that minus the [n] before them.
(double, double) _recent(List<double> values, {int n = 5}) {
  if (values.isEmpty) return (0, 0);
  final last = values.sublist(math.max(0, values.length - n));
  final prev = values.sublist(
    math.max(0, values.length - 2 * n),
    math.max(0, values.length - n),
  );
  final a = _avg(last);
  return (a, prev.isEmpty ? 0 : a - _avg(prev));
}

/// Five skills for the radar chart, each 0..100.
List<SkillLevel> skillLevels(Progress p, DateTime now) {
  List<double> vals(Set<String> kinds) => [
    for (final e in p.history)
      if (kinds.contains(e.kind) && e.value > 0) e.value,
  ];

  final (listen, listenT) = _recent(vals({'listen', 'gap'}));
  final (dict, dictT) = _recent(vals({'dict', 'repeat'}));
  final (pron, pronT) = _recent(vals({'read'}));
  final (mini, miniT) = _recent(vals({'mini'}));

  // Speaking: words per minute of free talk and reading aloud, 150 = full.
  final wpm = [
    for (final e in p.history)
      if ((e.kind == 'talk' || e.kind == 'read') && e.wpm > 0)
        (e.wpm / 150 * 100).clamp(0, 100).toDouble(),
  ];
  final (speak, speakT) = _recent(wpm);

  // Vocabulary: how much of the word book is still in memory now.
  final cards = p.cards.values.where((c) => c.lastReviewed != null).toList();
  final vocab = cards.isEmpty
      ? 0.0
      : _avg(cards.map((c) => c.strength(now) * 100)) *
            math.min(1, cards.length / 50);

  return [
    SkillLevel('Nghe hiểu', listen, listenT, 'Hiểu bao nhiêu khi nghe bài'),
    SkillLevel('Nghe chép', dict, dictT, 'Chép đúng bao nhiêu từ'),
    SkillLevel('Phát âm', pron, pronT, 'Máy nghe đúng bao nhiêu từ'),
    SkillLevel('Phản xạ', mini, miniT, 'Trả lời mini-story đúng'),
    SkillLevel('Nói trôi chảy', speak, speakT, 'Tốc độ nói so với 150 từ/phút'),
    SkillLevel('Từ vựng', vocab, 0, 'Từ còn nhớ, tính trên 50 từ'),
  ];
}

class Award {
  const Award(this.icon, this.title, this.detail, this.have, this.need);
  final String icon;
  final String title;
  final String detail;
  final double have;
  final double need;

  bool get earned => have >= need;
  double get progress => (have / need).clamp(0, 1).toDouble();
}

/// Words and phrases that have stayed in memory a week or more.
int rememberedCount(Progress p) => p.cards.values
    .where(
      (c) => c.stage == MemoryStage.known || c.stage == MemoryStage.mastered,
    )
    .length;

List<Award> badges(Progress p, DateTime now) {
  final streak = math.max(p.streak(now), p.longestStreak).toDouble();
  final hours = p.totalMinutes / 60;
  final remembered = rememberedCount(p).toDouble();
  final deep = p.lessons.values.where((l) => l.deepDays >= 7).length.toDouble();
  final perfectDict = p.history
      .where((e) => (e.kind == 'dict' || e.kind == 'gap') && e.value >= 100)
      .length
      .toDouble();
  final fast = p.listeningWpm;
  final looked = p.lookups.length.toDouble();
  final plays = p.totalGamePlays.toDouble();
  final topScore = p.gameBest.values
      .fold<int>(0, (a, b) => a > b ? a : b)
      .toDouble();
  final allGames = p.gamePlays.values.where((n) => n > 0).length.toDouble();
  return [
    Award('🔥', 'Khởi động', 'Học 3 ngày liền', streak, 3),
    Award('📅', 'Một tuần đều đặn', 'Học 7 ngày liền', streak, 7),
    Award('🏆', 'Thói quen thép', 'Học 30 ngày liền', streak, 30),
    Award('⏱️', 'Giờ đầu tiên', 'Luyện tổng 1 giờ', hours, 1),
    Award('🎧', 'Đôi tai chăm chỉ', 'Luyện tổng 10 giờ', hours, 10),
    Award('🚀', 'Trăm giờ', 'Luyện tổng 100 giờ', hours, 100),
    Award('🌱', 'Mầm từ vựng', 'Nhớ chắc 10 từ, cụm từ', remembered, 10),
    Award('🌳', 'Cây từ vựng', 'Nhớ chắc 100 từ, cụm từ', remembered, 100),
    Award('📚', 'Kho từ vựng', 'Nhớ chắc 500 từ, cụm từ', remembered, 500),
    Award('🔁', 'Lặp sâu', 'Nghe một bài đủ 7 ngày', deep, 1),
    Award('🎯', 'Tai thính', 'Nghe chép đúng 100%', perfectDict, 1),
    Award('⚡', 'Nghe tốc độ bản xứ', 'Nghe đúng ở 140 từ/phút', fast, 140),
    Award('🔎', 'Ham tra cứu', 'Tra 50 từ khác nhau', looked, 50),
    Award(
      '🧠',
      'Chăm ôn',
      'Trả lời 500 lượt ôn tập',
      p.answers.toDouble(),
      500,
    ),
    Award('🎮', 'Ham chơi ham học', 'Chơi đủ cả 4 trò chơi', allGames, 4),
    Award('🕹️', 'Game thủ', 'Chơi 30 lượt trò chơi', plays, 30),
    Award(
      '👑',
      'Kỷ lục gia',
      'Đạt 300 điểm trong một lượt chơi',
      topScore,
      300,
    ),
  ];
}

/// How many cards are in each memory stage.
Map<MemoryStage, int> stageCounts(Iterable<SrsCard> cards) {
  final out = {for (final s in MemoryStage.values) s: 0};
  for (final c in cards) {
    out[c.stage] = out[c.stage]! + 1;
  }
  return out;
}

/// Seconds per skill over the days [from]..[to] (inclusive).
Map<String, int> skillTotals(Progress p, DateTime from, DateTime to) {
  final out = <String, int>{};
  for (
    var d = DateTime(from.year, from.month, from.day);
    !d.isAfter(to);
    d = DateTime(d.year, d.month, d.day + 1)
  ) {
    final day = p.skillSeconds[dayKey(d)];
    var counted = 0;
    day?.forEach((k, v) {
      out[k] = (out[k] ?? 0) + v;
      counted += v;
    });
    // Time from before skills were counted shows as listening.
    final rest = p.secondsOn(d) - counted;
    if (rest > 0) out['listen'] = (out['listen'] ?? 0) + rest;
  }
  return out;
}

/// "1 giờ 5 phút", "12 phút", "40 giây".
String formatDuration(int seconds) {
  if (seconds < 60) return '$seconds giây';
  final m = seconds ~/ 60;
  if (m < 60) return '$m phút';
  final h = m ~/ 60, r = m % 60;
  return r == 0 ? '$h giờ' : '$h giờ $r phút';
}

/// Short form for chart labels: "1,5 g", "12 p".
String shortDuration(int seconds) {
  final m = seconds / 60;
  if (m < 60) return '${m.round()} p';
  final h = m / 60;
  return '${h.toStringAsFixed(h >= 10 ? 0 : 1).replaceAll('.', ',')} g';
}
