/// The weekly report: the last 7 days next to the 7 before.
library;

import '../models/progress.dart';
import 'games.dart';
import 'insights.dart';
import 'quests.dart';
import 'xp.dart';

/// One week of study, ending on [end] (inclusive).
class WeekNumbers {
  WeekNumbers(Progress p, this.end) {
    for (var i = 0; i < 7; i++) {
      final d = DateTime(end.year, end.month, end.day - 6 + i);
      days.add(d);
      final s = p.secondsOn(d);
      daySeconds.add(s);
      seconds += s;
      if (s >= 60) studyDays++;
      xp += p.xpOn(d);
      newCards += p.count(d, QuestMetric.newCards);
      answers += p.count(d, QuestMetric.answers);
      games += p.count(d, QuestMetric.games);
      listens += p.count(d, QuestMetric.listens);
      speaks += p.count(d, QuestMetric.speak);
    }
    final first = days.first;
    skills = skillTotals(p, first, end);
  }

  final DateTime end;
  final days = <DateTime>[];
  final daySeconds = <int>[];
  int seconds = 0;
  int studyDays = 0;
  int xp = 0;
  int newCards = 0;
  int answers = 0;
  int games = 0;
  int listens = 0;
  int speaks = 0;
  Map<String, int> skills = {};

  int get minutes => seconds ~/ 60;

  /// The skill with the most time, or null when nothing was done.
  String? get topSkill {
    String? best;
    var most = 0;
    skills.forEach((k, v) {
      if (v > most) {
        most = v;
        best = k;
      }
    });
    return best;
  }

  /// The day with the most time, or null when nothing was done.
  DateTime? get bestDay {
    var most = 0;
    DateTime? best;
    for (var i = 0; i < 7; i++) {
      if (daySeconds[i] > most) {
        most = daySeconds[i];
        best = days[i];
      }
    }
    return best;
  }
}

/// The report for the week ending on [now]'s day.
class WeeklyReport {
  WeeklyReport(Progress p, DateTime now)
    : week = WeekNumbers(p, DateTime(now.year, now.month, now.day)),
      before = WeekNumbers(p, DateTime(now.year, now.month, now.day - 7)),
      streak = p.streak(now),
      level = levelFor(p.totalXp),
      weakest = weakSounds(p.soundStats).firstOrNull;

  final WeekNumbers week;
  final WeekNumbers before;
  final int streak;
  final LevelInfo level;
  final SoundScore? weakest;

  bool get empty => week.seconds < 60 && week.xp == 0;

  /// Percent change of minutes, or null when the week before was empty.
  int? get minutesChange => _change(week.minutes, before.minutes);
  int? get xpChange => _change(week.xp, before.xp);

  static int? _change(int now, int then) =>
      then <= 0 ? null : ((now - then) * 100 / then).round();

  /// A short title for the week, kind and honest.
  String headline() {
    if (empty) return 'Tuần này còn trống, bắt đầu lại nhẹ nhàng nhé';
    final c = minutesChange;
    if (week.studyDays == 7) return 'Tuần trọn vẹn, ngày nào cũng học';
    if (c != null && c >= 20) return 'Bạn học nhiều hơn tuần trước $c%';
    if (c == null && week.studyDays >= 3) return 'Khởi đầu tuần rất tốt';
    if (week.studyDays >= 5) return 'Tuần học rất đều đặn';
    if (c != null && c <= -30) return 'Tuần này nhẹ hơn, tuần sau gỡ lại nhé';
    return 'Mỗi ngày một chút, tai bạn đang quen dần';
  }

  /// One gentle next step.
  String nextStep(int dailyGoal) {
    final w = weakest;
    if (empty) return 'Mở một bài nghe 10 phút để lấy lại nhịp.';
    if (week.studyDays < 4) {
      return 'Thử học ít nhất 4 ngày tuần tới, mỗi ngày $dailyGoal phút.';
    }
    if (w != null) {
      return 'Luyện thêm âm "${w.focus}", bạn mới đúng ${w.accuracy}%.';
    }
    if (week.speaks < 3) {
      return 'Tuần tới nói theo nhiều hơn để tai và miệng cùng tiến.';
    }
    return 'Giữ nhịp này và nghe sâu lại bài cũ một lần.';
  }

  /// "Thứ Hai", ... "Chủ nhật".
  static String weekday(DateTime d) => const [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ nhật',
  ][d.weekday - 1];

  /// "T2" ... "CN".
  static String shortDay(DateTime d) =>
      d.weekday == DateTime.sunday ? 'CN' : 'T${d.weekday + 1}';

  /// "8/12 đến 14/12".
  String range() {
    final a = week.days.first, b = week.days.last;
    return '${a.day}/${a.month} đến ${b.day}/${b.month}';
  }

  static String skillName(String? s) => s == null ? '' : Skill.label(s);
}
