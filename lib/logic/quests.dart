/// Daily quests, the quest chest and streak shields.
library;

import 'dart:math' as math;

import '../models/progress.dart';
import 'text_tools.dart';
import 'xp.dart';

/// What a quest counts. Most are per-day counters in [Progress.dayCounts].
class QuestMetric {
  static const minutes = 'minutes';
  static const xp = 'xp';
  static const answers = 'answers';
  static const remembered = 'remembered';
  static const listens = 'listens';
  static const speak = 'speak';
  static const dict = 'dict';
  static const good = 'good';
  static const combo = 'combo';
  static const newCards = 'newCards';
  static const lookups = 'lookups';
  static const games = 'games';
}

class Quest {
  const Quest({
    required this.id,
    required this.icon,
    required this.title,
    required this.metric,
    required this.target,
    required this.reward,
  });

  final String id;
  final String icon;
  final String title;
  final String metric;
  final int target;
  final int reward;

  int have(Progress p, DateTime day) => switch (metric) {
    QuestMetric.minutes => p.secondsOn(day) ~/ 60,
    QuestMetric.xp => p.xpOn(day),
    _ => p.count(day, metric),
  };

  double progress(Progress p, DateTime day) =>
      (have(p, day) / target).clamp(0, 1).toDouble();

  bool done(Progress p, DateTime day) => have(p, day) >= target;

  bool claimed(Progress p, DateTime day) =>
      p.claimedQuests[dayKey(day)]?.contains(id) ?? false;
}

/// A stable number for a day, so its quests and chest never change.
int daySeed(DateTime day) {
  var h = 17;
  for (final c in dayKey(day).codeUnits) {
    h = (h * 31 + c) & 0x3fffffff;
  }
  return h;
}

/// Three quests for [day]: one for time, one for practice, one for memory.
/// They get a little harder as the learner levels up.
List<Quest> dailyQuests(Progress p, DateTime day) {
  final r = math.Random(daySeed(day));
  final level = levelFor(p.totalXp).level;
  final tier = level >= 12 ? 3 : (level >= 6 ? 2 : 1);
  int t(int base) => base * tier;

  final goal = p.settings.dailyGoalMinutes;
  final minutes = (((goal / 2) / 5).round() * 5).clamp(5, 30) + (tier - 1) * 5;
  final time = Quest(
    id: 'time',
    icon: '⏱️',
    title: 'Học $minutes phút',
    metric: QuestMetric.minutes,
    target: minutes,
    reward: 15,
  );

  final practice = [
    Quest(
      id: 'listens',
      icon: '🎧',
      title: 'Nghe trọn ${t(2)} lượt bài',
      metric: QuestMetric.listens,
      target: t(2),
      reward: 20,
    ),
    Quest(
      id: 'speak',
      icon: '🗣️',
      title: 'Nói hoặc đọc to ${t(2)} lần',
      metric: QuestMetric.speak,
      target: t(2),
      reward: 20,
    ),
    Quest(
      id: 'dict',
      icon: '✍️',
      title: 'Làm ${t(2)} bài nghe chép',
      metric: QuestMetric.dict,
      target: t(2),
      reward: 20,
    ),
    Quest(
      id: 'good',
      icon: '🎯',
      title: 'Đạt từ 85% trở lên ${t(1)} lần',
      metric: QuestMetric.good,
      target: t(1),
      reward: 20,
    ),
    Quest(
      id: 'games',
      icon: '🎮',
      title: 'Chơi ${t(2)} lượt trò chơi',
      metric: QuestMetric.games,
      target: t(2),
      reward: 20,
    ),
  ];

  final cards = p.cards.length;
  final memory = <Quest>[
    if (cards >= 5)
      Quest(
        id: 'answers',
        icon: '🃏',
        title: 'Ôn ${t(15)} thẻ',
        metric: QuestMetric.answers,
        target: t(15),
        reward: 25,
      ),
    if (cards >= 8)
      Quest(
        id: 'remembered',
        icon: '🧠',
        title: 'Nhớ đúng ${t(8)} từ, cụm từ',
        metric: QuestMetric.remembered,
        target: t(8),
        reward: 25,
      ),
    if (cards >= 8)
      Quest(
        id: 'combo',
        icon: '🔥',
        title: 'Đúng liền ${t(5) + 3} thẻ',
        metric: QuestMetric.combo,
        target: t(5) + 3,
        reward: 25,
      ),
    Quest(
      id: 'newCards',
      icon: '🌱',
      title: 'Thêm ${t(5)} từ mới vào sổ',
      metric: QuestMetric.newCards,
      target: t(5),
      reward: 25,
    ),
    Quest(
      id: 'lookups',
      icon: '🔎',
      title: 'Chạm tra ${t(3)} từ trong bài',
      metric: QuestMetric.lookups,
      target: t(3),
      reward: 25,
    ),
  ];

  return [
    time,
    practice[r.nextInt(practice.length)],
    memory[r.nextInt(memory.length)],
  ];
}

bool allQuestsClaimed(Progress p, DateTime day) =>
    dailyQuests(p, day).every((q) => q.claimed(p, day));

class ChestReward {
  const ChestReward(this.xp, this.freeze);
  final int xp;
  final bool freeze;
}

/// What the day's chest holds: 20 to 50 XP, sometimes a streak shield.
ChestReward chestFor(Progress p, DateTime day) {
  final r = math.Random(daySeed(day) ^ 0x5bd1e995);
  final xp = 20 + r.nextInt(31);
  final shield = r.nextInt(4) == 0 && p.freezes < Progress.maxFreezes;
  return ChestReward(xp, shield);
}

/// Spends shields on missed days just before [now], when there are enough
/// to bridge the gap back to the streak. Returns the days covered.
int applyFreezes(Progress p, DateTime now) {
  if (p.freezes <= 0 || p.dailySeconds.isEmpty) return 0;
  var d = DateTime(now.year, now.month, now.day - 1);
  final missed = <DateTime>[];
  while (!p.keptOn(d) && missed.length <= p.freezes) {
    missed.add(d);
    d = DateTime(d.year, d.month, d.day - 1);
  }
  if (missed.isEmpty || missed.length > p.freezes || !p.keptOn(d)) return 0;
  for (final m in missed) {
    p.frozenDays.add(dayKey(m));
  }
  p.freezes -= missed.length;
  return missed.length;
}

/// One shield for every 7 days of streak. Returns true when one was given.
bool awardStreakFreeze(Progress p, DateTime now) {
  final s = p.streak(now);
  if (s < p.freezeAwardedAt) p.freezeAwardedAt = 0;
  if (s >= 7 && s ~/ 7 > p.freezeAwardedAt ~/ 7) {
    p.freezeAwardedAt = s;
    if (p.freezes < Progress.maxFreezes) {
      p.freezes++;
      return true;
    }
  }
  return false;
}
