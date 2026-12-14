/// The smart coach: what to do next, and a few facts about how you learn.
library;

import 'dart:math' as math;

import '../models/progress.dart';
import 'insights.dart';
import 'quests.dart';
import 'srs.dart';
import 'games.dart';
import 'xp.dart';

/// Where a tip's button leads.
enum TipAction {
  rescue,
  review,
  plan,
  shadow,
  dictation,
  mini,
  listen,
  talk,
  selfCheck,
  lessons,
  sounds,
  report,
  backup,
}

class Tip {
  const Tip(
    this.action,
    this.icon,
    this.title,
    this.reason,
    this.cta,
    this.score,
  );
  final TipAction action;
  final String icon;
  final String title;
  final String reason;
  final String cta;

  /// Higher comes first.
  final int score;
}

/// Cards already reviewed whose memory has dropped under 60%, weakest first.
List<SrsCard> fadingCards(Progress p, DateTime now) {
  final list =
      p.cards.values
          .where((c) => c.lastReviewed != null && c.strength(now) < 0.6)
          .toList()
        ..sort((a, b) => a.strength(now).compareTo(b.strength(now)));
  return list;
}

/// The best next steps, most useful first.
///
/// [planStep] is the next unfinished step of today's lesson plan, if any.
List<Tip> coachTips(
  Progress p,
  DateTime now, {
  required int due,
  String? planStep,
}) {
  final tips = <Tip>[];
  final fading = fadingCards(p, now);
  if (fading.isNotEmpty) {
    final w = fading.first;
    final pct = (w.strength(now) * 100).round();
    tips.add(
      Tip(
        TipAction.rescue,
        '🛟',
        'Cứu ${fading.length} từ sắp quên',
        '"${w.back}" chỉ còn khoảng $pct% trong trí nhớ. Ôn lại bây giờ là lúc nhớ lâu nhất.',
        'Cứu ngay',
        fading.length >= 5 ? 95 : 72,
      ),
    );
  }
  if (planStep != null) {
    tips.add(
      Tip(
        TipAction.plan,
        '🎯',
        planStep,
        'Bước tiếp theo trong kế hoạch 7 ngày của bài đang học.',
        'Học tiếp',
        88,
      ),
    );
  }
  if (due > 0) {
    tips.add(
      Tip(
        TipAction.review,
        '🃏',
        'Ôn $due thẻ đến hạn',
        'Ôn đúng hạn giúp mỗi thẻ ở lại trong trí nhớ lâu gấp đôi.',
        'Ôn thẻ',
        due >= 10 ? 84 : 66,
      ),
    );
  }

  // The weakest measured skill.
  final skills = skillLevels(p, now).where((s) => s.value > 0).toList()
    ..sort((a, b) => a.value.compareTo(b.value));
  if (skills.isNotEmpty && skills.first.value < 75) {
    final s = skills.first;
    final (action, cta) = switch (s.name) {
      'Phát âm' => (TipAction.shadow, 'Nhại giọng'),
      'Nghe chép' => (TipAction.dictation, 'Nghe chép'),
      'Phản xạ' => (TipAction.mini, 'Mini-story'),
      'Nói trôi chảy' => (TipAction.talk, 'Nói tự do'),
      'Từ vựng' => (TipAction.selfCheck, 'Tự kiểm tra'),
      _ => (TipAction.listen, 'Nghe bài'),
    };
    tips.add(
      Tip(
        action,
        '📈',
        'Nâng ${s.name.toLowerCase()}',
        '${s.name} đang ở ${s.value.round()} điểm, thấp nhất trong các kỹ năng của bạn.',
        cta,
        60,
      ),
    );
  }

  final weak = weakSounds(p.soundStats);
  if (weak.isNotEmpty) {
    final w = weak.first;
    tips.add(
      Tip(
        TipAction.sounds,
        '👂',
        'Luyện âm "${w.focus}"',
        'Bạn mới nghe đúng ${w.accuracy}% ở âm này. Vài phút luyện riêng giúp tai phân biệt rõ hơn.',
        'Luyện âm',
        58,
      ),
    );
  }

  final weekend =
      now.weekday == DateTime.sunday || now.weekday == DateTime.monday;
  if (weekend && p.studyDays >= 2) {
    tips.add(
      const Tip(
        TipAction.report,
        '📊',
        'Xem báo cáo tuần',
        'Tuần qua bạn học bao lâu, tiến bộ ở đâu, kèm thẻ thành tích lưu được thành ảnh.',
        'Xem báo cáo',
        45,
      ),
    );
  }

  final saved = p.lastBackup;
  if (p.studyDays >= 2 &&
      (saved == null || now.difference(saved).inDays >= 7)) {
    tips.add(
      Tip(
        TipAction.backup,
        '💾',
        'Sao lưu tiến độ',
        saved == null
            ? 'Bạn chưa sao lưu lần nào. Lưu ra file để khi cài bản mới không mất XP, từ đã học và chuỗi ngày.'
            : 'Lần sao lưu gần nhất đã hơn 7 ngày. Lưu bản mới để giữ tiến độ của tuần này.',
        'Sao lưu',
        40,
      ),
    );
  }

  final minutes = p.secondsOn(now) ~/ 60;
  final goal = p.settings.dailyGoalMinutes;
  if (minutes < goal) {
    tips.add(
      Tip(
        TipAction.listen,
        '🎧',
        'Còn ${goal - minutes} phút để đủ mục tiêu',
        minutes == 0
            ? 'Bắt đầu bằng một lượt nghe, chỉ vài phút là chuỗi ngày được giữ.'
            : 'Nghe thêm một lượt bài là gần đủ.',
        'Nghe bài',
        minutes == 0 ? 70 : 50,
      ),
    );
  }

  if (tips.isEmpty) {
    tips.add(
      const Tip(
        TipAction.lessons,
        '🌟',
        'Hôm nay bạn đã làm rất tốt',
        'Muốn học thêm thì mở một bài mới hoặc nghe lại bài cũ ở tốc độ nhanh hơn.',
        'Mở bài học',
        1,
      ),
    );
  }
  tips.sort((a, b) => b.score.compareTo(a.score));
  return tips;
}

/// Short facts about the learner's own habits, for the coach card.
List<String> coachFacts(Progress p, DateTime now) {
  final out = <String>[];

  // The hour with the most practice.
  final total = p.hourSeconds.fold(0, (a, b) => a + b);
  if (total >= 600) {
    var best = 0;
    for (var h = 1; h < 24; h++) {
      if (p.hourSeconds[h] > p.hourSeconds[best]) best = h;
    }
    out.add(
      'Bạn học nhiều nhất vào khoảng $best giờ. Đặt nhắc học lúc đó để giữ nhịp.',
    );
  }

  // This week against last week.
  int week(int back) {
    var s = 0;
    for (var i = 0; i < 7; i++) {
      s += p.secondsOn(DateTime(now.year, now.month, now.day - back * 7 - i));
    }
    return s;
  }

  final thisWeek = week(0), lastWeek = week(1);
  if (thisWeek >= 60 && lastWeek >= 60) {
    final diff = thisWeek - lastWeek;
    out.add(
      diff >= 0
          ? '7 ngày qua bạn học ${formatDuration(thisWeek)}, nhiều hơn 7 ngày trước đó ${formatDuration(diff)}.'
          : '7 ngày qua bạn học ${formatDuration(thisWeek)}, ít hơn 7 ngày trước đó ${formatDuration(-diff)}.',
    );
  }

  // When the next level comes at the current pace.
  var xp7 = 0;
  for (var i = 0; i < 7; i++) {
    xp7 += p.xpOn(DateTime(now.year, now.month, now.day - i));
  }
  if (xp7 > 0) {
    final lv = levelFor(p.totalXp);
    final days = math.max(1, (lv.toNext / (xp7 / 7)).ceil());
    out.add(
      'Với nhịp 7 ngày qua, khoảng $days ngày nữa bạn lên cấp ${lv.level + 1}.',
    );
  }

  final remembered = rememberedCount(p);
  if (remembered > 0) {
    out.add(
      'Bạn đã nhớ chắc $remembered từ, cụm từ, mỗi lần ôn đúng hạn là thêm một từ ở lại lâu.',
    );
  }
  return out;
}

/// The word of the day: one card that most needs attention, the same all day.
SrsCard? wordOfDay(Progress p, DateTime now) {
  final pool =
      p.cards.values
          .where((c) => c.kind != 'pron' && c.front != c.back)
          .toList()
        ..sort((a, b) {
          final s = a.strength(now).compareTo(b.strength(now));
          return s != 0 ? s : a.id.compareTo(b.id);
        });
  if (pool.isEmpty) return null;
  final top = pool.sublist(0, math.min(5, pool.length));
  return top[daySeed(now) % top.length];
}
